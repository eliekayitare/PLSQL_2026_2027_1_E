from decimal import Decimal

from django import forms
from django.core.validators import MinValueValidator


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
    purpose = forms.CharField(max_length=1000, strip=True, min_length=10)
    target_commodity_id = forms.IntegerField(min_value=1)
    repayment_term_months = forms.ChoiceField(
        choices=(
            ("3", "3 months"),
            ("6", "6 months"),
            ("9", "9 months"),
            ("12", "12 months"),
            ("18", "18 months"),
            ("24", "24 months"),
            ("36", "36 months"),
        ),
        initial="12",
    )

    def __init__(self, *args, commodities=(), **kwargs):
        super().__init__(*args, **kwargs)
        if commodities:
            self.fields["target_commodity_id"] = forms.ChoiceField(
                label="Planned commodity",
                choices=[("", "Choose a commodity")]
                + [
                    (str(item["commodity_id"]), item["commodity_name"])
                    for item in commodities
                ],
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


class AdminPasswordResetForm(forms.Form):
    password = forms.CharField(
        min_length=12,
        max_length=256,
        widget=forms.PasswordInput(
            attrs={"autocomplete": "new-password", "class": "form-control"}
        ),
    )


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


class HarvestSaleForm(forms.Form):
    harvest_id = forms.IntegerField(min_value=1)
    quantity_kg = forms.DecimalField(
        max_digits=10,
        decimal_places=2,
        validators=[MinValueValidator(Decimal("0.01"))],
    )
    price_per_kg = forms.DecimalField(
        max_digits=12,
        decimal_places=2,
        validators=[MinValueValidator(Decimal("0.01"))],
    )


class HarvestSeasonForm(forms.Form):
    season_code = forms.RegexField(
        regex=r"^[A-Za-z0-9._-]{1,20}$",
        max_length=20,
        strip=True,
    )
    start_date = forms.DateField()
    end_date = forms.DateField()

    def clean(self):
        cleaned_data = super().clean()
        start_date = cleaned_data.get("start_date")
        end_date = cleaned_data.get("end_date")
        if start_date and end_date and end_date <= start_date:
            self.add_error("end_date", "End date must be after start date.")
        return cleaned_data


class HarvestSeasonRenameForm(forms.Form):
    season_code = forms.RegexField(
        regex=r"^[A-Za-z0-9._-]{1,20}$",
        max_length=20,
        strip=True,
    )


class CommodityPricePolicyForm(forms.Form):
    commodity_id = forms.IntegerField(min_value=1)
    minimum_price_rwf = forms.DecimalField(
        max_digits=12,
        decimal_places=2,
        validators=[MinValueValidator(Decimal("0.01"))],
    )
    agreed_price_rwf = forms.DecimalField(
        max_digits=12,
        decimal_places=2,
        validators=[MinValueValidator(Decimal("0.01"))],
    )
    maximum_price_rwf = forms.DecimalField(
        max_digits=12,
        decimal_places=2,
        validators=[MinValueValidator(Decimal("0.01"))],
    )

    def __init__(self, *args, commodities=(), **kwargs):
        super().__init__(*args, **kwargs)
        if commodities:
            self.fields["commodity_id"] = forms.ChoiceField(
                choices=[("", "Choose a commodity")]
                + [
                    (str(item["commodity_id"]), item["commodity_name"])
                    for item in commodities
                ]
            )

    def clean(self):
        cleaned_data = super().clean()
        minimum = cleaned_data.get("minimum_price_rwf")
        agreed = cleaned_data.get("agreed_price_rwf")
        maximum = cleaned_data.get("maximum_price_rwf")
        if minimum and agreed and maximum and not minimum <= agreed <= maximum:
            self.add_error(
                "agreed_price_rwf",
                "Prices must be ordered: minimum, agreed, then maximum.",
            )
        return cleaned_data


class CreditRiskPolicyForm(forms.Form):
    base_interest_rate_pct = forms.DecimalField(
        max_digits=5,
        decimal_places=2,
        min_value=Decimal("0"),
        max_value=Decimal("15"),
    )
    late_payment_premium_pct = forms.DecimalField(
        max_digits=5,
        decimal_places=2,
        min_value=Decimal("0"),
        max_value=Decimal("15"),
    )
    default_premium_pct = forms.DecimalField(
        max_digits=5,
        decimal_places=2,
        min_value=Decimal("0"),
        max_value=Decimal("15"),
    )
    maximum_interest_rate_pct = forms.DecimalField(
        max_digits=5,
        decimal_places=2,
        min_value=Decimal("0"),
        max_value=Decimal("15"),
    )
    grace_period_days = forms.IntegerField(min_value=0, max_value=180)

    def clean(self):
        cleaned_data = super().clean()
        base_rate = cleaned_data.get("base_interest_rate_pct")
        maximum_rate = cleaned_data.get("maximum_interest_rate_pct")
        if base_rate is not None and maximum_rate is not None:
            if base_rate > maximum_rate:
                self.add_error(
                    "base_interest_rate_pct",
                    "The base rate cannot exceed the maximum rate.",
                )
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
