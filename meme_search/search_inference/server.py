"""Internal SigLIP and mLateOn inference. Each model is loaded only when requested."""

import base64
import binascii
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from io import BytesIO
import json
import logging
import os
from pathlib import Path
import re
from threading import Lock

from huggingface_hub import snapshot_download
from huggingface_hub.errors import LocalEntryNotFoundError
import numpy as np
from PIL import Image, ImageOps


SIGLIP = "google/siglip2-base-patch16-224"
MLATEON = "litert-community/mLateOn"
THREADS = int(os.getenv("SEARCH_MODEL_THREADS", "4"))
MODEL_FILES = {
    SIGLIP: ["config.json", "model.safetensors", "preprocessor_config.json",
             "tokenizer.json", "tokenizer_config.json", "special_tokens_map.json"],
    MLATEON: ["mLateOn_wi8fc.tflite", "tokenizer.json"],
}
MODELS = {}
LOAD_LOCKS = {}
MODEL_LOCK = Lock()


class Siglip:
    def __init__(self, folder):
        import torch
        from transformers import AutoImageProcessor, AutoTokenizer, SiglipModel

        torch.set_num_threads(THREADS)
        self.torch = torch
        self.tokenizer = AutoTokenizer.from_pretrained(folder, local_files_only=True, use_fast=True)
        self.processor = AutoImageProcessor.from_pretrained(folder, local_files_only=True, use_fast=False)
        self.model = SiglipModel.from_pretrained(folder, local_files_only=True).eval()

    def embed(self, payload):
        with self.torch.inference_mode():
            if "image" in payload:
                with Image.open(BytesIO(base64.b64decode(payload["image"], validate=True))) as image:
                    rgb = ImageOps.exif_transpose(image).convert("RGB")
                result = self.model.get_image_features(**self.processor(images=[rgb], return_tensors="pt"))
            else:
                tokens = self.tokenizer([payload["text"]], max_length=64, padding="max_length",
                                        truncation=True, return_tensors="pt")
                result = self.model.get_text_features(input_ids=tokens.input_ids)
            vector = result if isinstance(result, self.torch.Tensor) else result.pooler_output
            return self.torch.nn.functional.normalize(vector.float(), dim=-1)[0].tolist()


class LateOn:
    def __init__(self, folder):
        from ai_edge_litert.interpreter import Interpreter
        from tokenizers import Tokenizer

        self.tokenizer = Tokenizer.from_file(str(folder / "tokenizer.json"))
        self.tokenizer.no_padding()
        self.tokenizer.enable_truncation(511)
        self.interpreter = Interpreter(model_path=str(folder / "mLateOn_wi8fc.tflite"), num_threads=THREADS)
        self.signatures = sorted(int(name.split("_")[1]) for name in self.interpreter.get_signature_list())
        self.runners = {}

    def encode(self, text, prefix):
        tokens = self.tokenizer.encode(text).ids
        if tokens[0] != 2 or tokens[-1] != 1:
            raise RuntimeError("Unexpected mLateOn tokenizer framing")
        ids = [tokens[0], prefix, *tokens[1:]]
        size = next(length for length in self.signatures if len(ids) <= length)
        if size not in self.runners:
            self.runners[size] = self.interpreter.get_signature_runner(f"encode_{size}")
        inputs = np.full((1, size), 4, np.int32)
        mask = np.zeros_like(inputs)
        inputs[0, :len(ids)] = ids
        mask[0, :len(ids)] = 1
        output = self.runners[size](input_ids=inputs, attention_mask=mask)["output_0"][0, :len(ids)]
        if output.shape != (len(ids), 128) or not np.isfinite(output).all():
            raise RuntimeError("Invalid mLateOn model output")
        return output

    def document(self, text):
        return base64.b64encode(self.encode(text, 256001).astype("<f4").tobytes()).decode("ascii")

    def rerank(self, text, documents):
        query = self.encode(text, 256000)
        scores = []
        for document in documents:
            values = np.frombuffer(base64.b64decode(document, validate=True), dtype="<f4").reshape(-1, 128)
            if not 0 < len(values) <= 512 or not np.isfinite(values).all():
                raise ValueError("Invalid document token vectors")
            scores.append(float((query @ values.T).max(axis=1).sum()))
        return scores


def load_model(model, revision):
    key = (model, revision)
    with MODEL_LOCK:
        load_lock = LOAD_LOCKS.setdefault(key, Lock())
    with load_lock:
        if key not in MODELS:
            files = MODEL_FILES[model]
            try:
                folder = Path(snapshot_download(model, revision=revision, local_files_only=True))
                if not all((folder / name).is_file() for name in files):
                    raise LocalEntryNotFoundError("Incomplete model snapshot")
            except LocalEntryNotFoundError:
                folder = Path(snapshot_download(model, revision=revision, allow_patterns=files))
            implementation = Siglip if model == SIGLIP else LateOn
            MODELS[key] = (implementation(folder), Lock())
        return MODELS[key]


class InferenceHandler(BaseHTTPRequestHandler):
    def reply(self, status, value):
        body = json.dumps(value, allow_nan=False).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        try:
            self.wfile.write(body)
        except (BrokenPipeError, ConnectionResetError):
            pass

    def do_GET(self):
        if self.path == "/health":
            self.reply(200, {"ok": True})
        else:
            self.reply(404, {"error": "Unknown endpoint"})

    def do_POST(self):
        expected_model = {"/embedding": SIGLIP, "/document": MLATEON, "/rerank": MLATEON}.get(self.path)
        if expected_model is None:
            self.reply(404, {"error": "Unknown endpoint"})
            return
        try:
            length = int(self.headers.get("Content-Length", 0))
            if not 0 < length <= 64 * 1024 * 1024:
                self.reply(413, {"error": "Invalid request size"})
                return
            payload = json.loads(self.rfile.read(length))
            revision = payload["revision"]
            if payload["model"] != expected_model or not re.fullmatch("[0-9a-f]{40}", revision):
                raise ValueError("Unsupported model or revision")
            model, lock = load_model(expected_model, revision)
            with lock:
                if self.path == "/embedding":
                    result = {"embedding": model.embed(payload)}
                elif self.path == "/document":
                    result = {"tokens": model.document(payload["text"])}
                else:
                    result = {"scores": model.rerank(payload["text"], payload["documents"])}
            self.reply(200, result)
        except (ValueError, TypeError, KeyError, binascii.Error):
            self.reply(400, {"error": "Invalid inference input"})
        except Exception:
            logging.exception("Inference failed")
            self.reply(503, {"error": "Inference failed"})


if __name__ == "__main__":
    ThreadingHTTPServer(("0.0.0.0", 8000), InferenceHandler).serve_forever()
