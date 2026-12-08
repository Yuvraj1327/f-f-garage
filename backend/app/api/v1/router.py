"""Aggregates every v1 router. Add new resource routers here."""

from fastapi import APIRouter

from app.api.v1.endpoints import (
    admin_availability,
    admin_catalog,
    admin_dashboard,
    admin_drivers,
    admin_garage,
    admin_management,
    admin_service_areas,
    assignments,
    billing,
    bookings,
    catalog,
    experience,
    health,
    maps,
    notifications,
    payments,
    profiles,
    support,
    vehicles,
)

api_router = APIRouter()
api_router.include_router(health.router)
api_router.include_router(profiles.router)
api_router.include_router(admin_dashboard.router)
api_router.include_router(admin_drivers.router)
api_router.include_router(admin_garage.router)
api_router.include_router(catalog.router)
api_router.include_router(admin_catalog.router)
api_router.include_router(admin_service_areas.router)
api_router.include_router(admin_availability.router)
api_router.include_router(bookings.router)
api_router.include_router(bookings.admin_router)
api_router.include_router(payments.router)
api_router.include_router(payments.webhook_router)
api_router.include_router(payments.admin_router)
api_router.include_router(assignments.admin_router)
api_router.include_router(assignments.driver_router)
api_router.include_router(billing.router)
api_router.include_router(billing.driver_router)
api_router.include_router(billing.admin_router)
api_router.include_router(notifications.router)
api_router.include_router(support.router)
api_router.include_router(maps.router)
api_router.include_router(vehicles.router)
api_router.include_router(experience.router)
api_router.include_router(experience.admin_router)
api_router.include_router(admin_management.customers_router)
api_router.include_router(admin_management.reviews_router)
api_router.include_router(admin_management.customer_review_router)
api_router.include_router(admin_management.analytics_router)
api_router.include_router(admin_management.refunds_router)
api_router.include_router(admin_management.reports_router)
api_router.include_router(admin_management.notifications_router)
