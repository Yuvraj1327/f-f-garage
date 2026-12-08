"""Reviews: a customer rates a completed booking, an admin publishes or hides it."""

from uuid import UUID

from app.core.errors import ConflictError, NotFoundError
from app.db.admin_management_repository import AdminInsightsRepository, ReviewRepository
from app.db.booking_repository import BookingRepository
from app.domain import booking as rules
from app.domain.enums import BookingStatus
from app.schemas.admin_management import (
    AdminReviewPage,
    BookingReviewState,
    ReviewCreate,
    ReviewModerated,
    ReviewOut,
    ReviewStatus,
    ReviewSummary,
)
from app.schemas.profile import ProfileOut


class ReviewService:
    def __init__(
        self,
        reviews: ReviewRepository,
        bookings: BookingRepository,
        insights: AdminInsightsRepository,
    ) -> None:
        self._reviews = reviews
        self._bookings = bookings
        self._insights = insights

    def _own_booking(self, customer: ProfileOut, booking_id: UUID):
        booking = self._bookings.get(booking_id)
        # Someone else's booking is reported exactly like one that does not exist.
        if booking is None or booking.customer_id != customer.id:
            raise NotFoundError("Booking not found")
        return booking

    def state(self, customer: ProfileOut, booking_id: UUID) -> BookingReviewState:
        booking = self._own_booking(customer, booking_id)
        review = self._reviews.get_for_booking(booking_id)
        return BookingReviewState(
            can_review=booking.status is BookingStatus.COMPLETED and review is None,
            review=review,
        )

    def submit(self, customer: ProfileOut, booking_id: UUID, payload: ReviewCreate) -> ReviewOut:
        booking = self._own_booking(customer, booking_id)
        if booking.status is not BookingStatus.COMPLETED:
            raise ConflictError("You can review a booking once the service is completed")
        if self._reviews.get_for_booking(booking_id) is not None:
            raise ConflictError("This booking has already been reviewed")
        return self._reviews.create(
            booking_id=booking_id,
            customer_id=customer.id,
            rating=payload.rating,
            comment=payload.comment,
        )

    # ---- admin -----------------------------------------------------------------------
    def admin_list(
        self,
        *,
        status: ReviewStatus | None,
        rating: int | None,
        q: str | None,
        limit: int,
        offset: int,
    ) -> AdminReviewPage:
        items, total = self._insights.reviews(
            status=status, rating=rating, q=q, limit=limit, offset=offset
        )
        for item in items:
            item.booking_code = rules.booking_code(item.booking_number)
        return AdminReviewPage(items=items, total=total, limit=limit, offset=offset)

    def summary(self) -> ReviewSummary:
        return self._insights.review_summary()

    def moderate(self, admin: ProfileOut, review_id: UUID, status: ReviewStatus) -> ReviewModerated:
        result = self._reviews.moderate(review_id, status=status, admin_id=admin.id)
        if result is None:
            raise NotFoundError("Review not found")
        return result
