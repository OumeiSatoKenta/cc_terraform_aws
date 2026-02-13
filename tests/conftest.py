import importlib.util
import sys
from pathlib import Path

LAMBDA_DIR = Path(__file__).parent.parent / "lambda"


def load_lambda_module(func_dir: str, module_name: str = "index"):
    """Lambda関数のモジュールを指定パスから明示的にロードする。

    同名の index.py が複数存在するため、sys.path ではなく
    importlib.util.spec_from_file_location で明示的にファイルパスを指定する。
    """
    file_path = LAMBDA_DIR / func_dir / f"{module_name}.py"
    # 一意なモジュール名を付与して衝突を防止
    qualified_name = f"lambda_{func_dir}_{module_name}"
    if qualified_name in sys.modules:
        return sys.modules[qualified_name]
    spec = importlib.util.spec_from_file_location(qualified_name, file_path)
    module = importlib.util.module_from_spec(spec)
    sys.modules[qualified_name] = module
    spec.loader.exec_module(module)
    return module
