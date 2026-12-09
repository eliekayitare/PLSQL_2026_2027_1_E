"""Root URL routing for the Delivery Delay & Seller Penalty API."""
from django.http import JsonResponse
from django.urls import include, path


def handler404(request, exception=None):
    return JsonResponse(
        {'ok': False, 'error': f'Endpoint not found: {request.path}', 'code': 'NOT_FOUND'},
        status=404,
    )


def handler500(request):
    return JsonResponse(
        {'ok': False, 'error': 'Internal server error.', 'code': 'INTERNAL_ERROR'},
        status=500,
    )


urlpatterns = [
    path('api/', include('api.urls')),
]
