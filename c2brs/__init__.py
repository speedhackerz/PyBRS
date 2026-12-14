# C2Brs - C to BrightScript converter
# Copyright (C) 2026  BrightScript Runtime Project Contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""C to BrightScript transpiler."""
from .converter import convert_c, convert_c_file

__all__ = ["convert_c", "convert_c_file"]
