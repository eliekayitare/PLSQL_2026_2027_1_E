from decimal import Decimal

from django import forms
from django.core.validators import MaxValueValidator, MinValueValidator


class LoginForm(forms.Form):
    username = forms.CharField(max_length=100, widget=forms.TextInput(
        attrs={"autocomplete": "username", "class": "form-control"}
    ))
    password = forms.CharField(
        max_length=256,
        widget=forms.PasswordInput(
            attrs={"autocomplete": "current-password", "class": "form-control"}
        ),
    )


class ChatForm(forms.Form):
    question = forms.CharField(
        max_length=1000,
        widget=forms.Textarea(
            attrs={
                "class": "form-control",
                "rows": 3,
                "placeholder": "Ask about AgriFin data or your own account",
                "maxlength": "1000",
            }
        ),
    )


class LoanApplicationForm(forms.Form):
    amount = forms.DecimalField(
        label="Requested amount (RWF)",
        max_digits=12,
        decimal_places=2,
        validators=[MinValueValidator(Decimal("0.01"))],
        widget=forms.NumberInput(
            attrs={"class": "form-control", "min": "0.01", "step": "0.01"}
        ),
    )
    interest_rate = forms.DecimalField(
        label="Interest rate (%)",
        max_digits=5,
        decimal_places=2,
        validators=[
            MinValueValidator(Decimal("0")),
            MaxValueValidator(Decimal("15")),
        ],
        widget=forms.NumberInput(
            attrs={"class": "form-control", "min": "0", "max": "15", "step": "0.01"}
        ),
    )


class OfficerLoanReviewForm(forms.Form):
    decision = forms.ChoiceField(choices=(("APPROVED", "Approve"), ("REJECTED", "Reject")))
    notes = forms.CharField(max_length=1000, required=False, strip=True)


class HarvestReviewForm(forms.Form):
    decision = forms.ChoiceField(choices=(("VERIFIED", "Verify"), ("REJECTED", "Reject")))
    notes = forms.CharField(max_length=1000, required=False, strip=True)


class RepaymentForm(forms.Form):
    loan_id = forms.IntegerField(min_value=1)
    amount_paid = forms.DecimalField(
        max_digits=12,
        decimal_places=2,
        validators=[MinValueValidator(Decimal("0.01"))],
    )
    payment_date = forms.DateField()


class AdminUserCreateForm(forms.Form):
    username = forms.RegexField(
        regex=r"^[A-Za-z0-9._-]{3,100}$",
        max_length=100,
    )
    password = forms.CharField(min_length=12, max_length=256)
    role_name = forms.ChoiceField(
        choices=(
            ("FARMER", "Farmer"),
            ("MARKET_OFFICER", "Market Officer"),
            ("SYSTEM_ADMIN", "System Admin"),
        )
    )
    farmer_id = forms.IntegerField(min_value=1, required=False)

    def clean(self):
        cleaned_data = super().clean()
        role_name = cleaned_data.get("role_name")
        farmer_id = cleaned_data.get("farmer_id")
        if role_name == "FARMER" and farmer_id is None:
            self.add_error("farmer_id", "Select an existing farmer record.")
        elif role_name != "FARMER" and farmer_id is not None:
            self.add_error("farmer_id", "Staff accounts cannot be linked to a farmer.")
        return cleaned_data


class FarmerAccountCreateForm(forms.Form):
    name = forms.CharField(max_length=200, strip=True)
    district_id = forms.IntegerField(min_value=1)
    username = forms.RegexField(
        regex=r"^[A-Za-z0-9._-]{3,100}$",
        max_length=100,
    )
    password = forms.CharField(min_length=12, max_length=256)
    password_confirm = forms.CharField(min_length=12, max_length=256)

    def clean(self):
        cleaned_data = super().clean()
        if (
            cleaned_data.get("password")
            and cleaned_data.get("password_confirm")
            and cleaned_data["password"] != cleaned_data["password_confirm"]
        ):
            self.add_error("password_confirm", "The passwords do not match.")
        return cleaned_data


class HarvestForm(forms.Form):
    commodity_id = forms.ChoiceField(
        label="Commodity",
        choices=(),
        widget=forms.Select(attrs={"class": "form-select"}),
    )
    season_code = forms.ChoiceField(
        label="Current season",
        choices=(),
        widget=forms.Select(attrs={"class": "form-select"}),
    )
    harvest_date = forms.DateField(
        label="Harvest date",
        widget=forms.DateInput(attrs={"type": "date", "class": "form-control"}),
    )
    quantity_kg = forms.DecimalField(
        label="Quantity (kg)",
        max_digits=10,
        decimal_places=2,
        validators=[MinValueValidator(Decimal("0.01"))],
        widget=forms.NumberInput(
            attrs={"class": "form-control", "min": "0.01", "step": "0.01"}
        ),
    )
    listing_price = forms.DecimalField(
        label="Your listing price (RWF per kg)",
        max_digits=12,
        decimal_places=2,
        validators=[MinValueValidator(Decimal("0.01"))],
        widget=forms.NumberInput(
            attrs={"class": "form-control", "min": "0.01", "step": "0.01"}
        ),
    )

    def __init__(self, *args, commodities=(), seasons=(), **kwargs):
        super().__init__(*args, **kwargs)
        self.fields["commodity_id"].choices = [("", "Choose a commodity")] + [
            (str(item["commodity_id"]), item["commodity_name"])
            for item in commodities
        ]
        self.fields["season_code"].choices = [("", "Choose a season")] + [
            (item["season_code"], item["season_code"]) for item in seasons
        ]
