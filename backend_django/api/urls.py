"""API URL routing."""
from django.urls import path

from api import views

urlpatterns = [
    path('health', views.health_view, name='api-health'),
    path('auth/login', views.auth_login_view, name='api-auth-login'),
    path('auth/logout', views.auth_logout_view, name='api-auth-logout'),
    path('auth/me', views.auth_me_view, name='api-auth-me'),
    path('overview', views.overview_view, name='api-overview'),
    path('orders', views.orders_view, name='api-orders'),
    path('orders/<int:order_id>/cancel', views.order_cancel_view, name='api-order-cancel'),
    path('shipments/<int:order_id>/pack', views.shipment_pack_view, name='api-shipment-pack'),
    path('shipments/<int:order_id>/assign-courier', views.shipment_assign_courier_view, name='api-shipment-assign-courier'),
    path('shipments/<int:order_id>/pickup', views.shipment_pickup_view, name='api-shipment-pickup'),
    path('shipments/<int:order_id>/deliver', views.shipment_deliver_view, name='api-shipment-deliver'),
    path('products', views.products_view, name='api-products'),
    path('products/<int:product_id>', views.product_detail_view, name='api-product-detail'),
    path('reviews', views.reviews_view, name='api-reviews'),
    path('sla-ledger', views.sla_ledger_view, name='api-sla-ledger'),
    path('etl/rejections', views.etl_rejections_view, name='api-etl-rejections'),
    path('audit-history', views.audit_history_view, name='api-audit-history'),
]
