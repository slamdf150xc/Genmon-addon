# genservext.py - Extension module for genserv.py
import sys

def patch_csp_header():
    """Cleanly open up CSP restrictions for local development mapping."""
    try:
        main_module = sys.modules.get('__main__')
        if main_module is None or not hasattr(main_module, 'app'):
            return

        app = main_module.app

        def add_header_with_csp_override(response):
            response.headers["Cache-Control"] = "no-cache, no-store, must-revalidate, private, max-age=0"
            response.headers["Pragma"] = "no-cache"
            response.headers["Expires"] = "-1"
            response.headers["X-Content-Type-Options"] = "nosniff"
            response.headers["Referrer-Policy"] = "strict-origin-when-cross-origin"

            if "X-Frame-Options" in response.headers:
                del response.headers["X-Frame-Options"]

            # Relax CSP completely for local testing
            response.headers["Content-Security-Policy"] = "default-src 'self' * 'unsafe-inline' 'unsafe-eval' data: blob:;"
            return response

        app.after_request_funcs[None] = []
        app.after_request(add_header_with_csp_override)

    except Exception as e:
        pass

patch_csp_header()
