"""Build selection shared by packaging, icon compilation, and runtime audits."""
import os

VARIANT = os.environ.get('MAWJ_VARIANT', 'modern')
if VARIANT not in ('modern', 'compatibility'):
    raise ValueError('MAWJ_VARIANT must be modern or compatibility')
MINIMUM_IOS = '17.0' if VARIANT == 'compatibility' else '26.0'
