"""Render a Typst diagram to PDF, SVG, PNG, and AVIF assets."""

import os
import subprocess
import sys

from convert_assets import PNG_PPI, compress_svg, finalize_assets


def render_typst(input_file: str) -> None:
    """Compile a Typst file to PDF, SVG, PNG, and AVIF outputs."""
    base_path = os.path.splitext(input_file)[0]
    compile_cmd = ["typst", "compile", input_file]

    print("Compiling Typst → PDF")
    subprocess.run(compile_cmd, check=True)

    print("Compiling Typst → SVG")
    svg_path = f"{base_path}.svg"
    subprocess.run([*compile_cmd, svg_path, "-f", "svg", "--pages", "1"], check=True)
    compress_svg(svg_path)

    print(f"Compiling Typst → PNG ({PNG_PPI} ppi)")
    subprocess.run(
        [*compile_cmd, f"{base_path}.png", "--pages", "1", "--ppi", PNG_PPI],
        check=True,
    )
    finalize_assets(base_path)


if __name__ == "__main__":
    render_typst(sys.argv[1])

    print("\nUpdate readme table listing all figures in assets/")
    # Best effort: assets are already written, so a failed update keeps the render.
    subprocess.run(
        [sys.executable, f"{os.path.dirname(__file__)}/update_readme_table.py"],
        check=False,
    )
