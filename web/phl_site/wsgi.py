"""Entry point for a web server (not needed for runserver)."""
import os

from django.core.wsgi import get_wsgi_application

os.environ.setdefault("DJANGO_SETTINGS_MODULE", "phl_site.settings")
application = get_wsgi_application()
