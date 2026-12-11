
from pathlib import Path

import matplotlib
matplotlib.use("Agg")

import matplotlib.pyplot as plt


def _number(value):
    """Convert a database value to a usable number."""
    try:
        number = float(value)

        if not (number == number and abs(number) != float("inf")):
            return 0

        return number
    except (TypeError, ValueError):
        return 0


def _save_chart(figure, output_path):
    """Save a chart as a PNG image."""
    figure.tight_layout()
    figure.savefig(output_path, dpi=150, bbox_inches="tight")
    plt.close(figure)


def _show_no_data(axis, message="No data available"):
    axis.text(
        0.5,
        0.5,
        message,
        horizontalalignment="center",
        verticalalignment="center",
        transform=axis.transAxes
    )
    axis.set_axis_off()


def generate_analytics_charts(
    summary,
    attack_distribution,
    destination_ports,
    attack_port_distribution,
    flow_characteristics,
    prediction_comparison,
    output_directory
):
    """
    Generate all NTAIMS analytics charts.

    Data is supplied by Flask after retrieving it from Oracle.
    """

    output_directory = Path(output_directory)
    output_directory.mkdir(parents=True, exist_ok=True)

    generated_files = {}

    # 1. Benign versus malicious traffic
    benign = _number(summary.get("benign_records", 0))
    malicious = _number(summary.get("malicious_records", 0))

    figure, axis = plt.subplots(figsize=(7, 5))

    if benign + malicious > 0:
        axis.pie(
            [benign, malicious],
            labels=["Benign", "Malicious"],
            autopct="%1.1f%%",
            startangle=90
        )
        axis.set_title("Benign and Malicious Traffic")
    else:
        _show_no_data(axis)

    path = output_directory / "traffic_classification.png"
    _save_chart(figure, path)
    generated_files["traffic_classification"] = path

    # 2. Attack category distribution
    figure, axis = plt.subplots(figsize=(10, 5))

    labels = [
        str(row.get("actual_label", "Unknown"))
        for row in attack_distribution
    ]

    counts = [
        _number(row.get("record_count", 0))
        for row in attack_distribution
    ]

    if labels:
        axis.bar(labels, counts)
        axis.set_title("Traffic Records by Attack Category")
        axis.set_xlabel("Attack Category")
        axis.set_ylabel("Number of Records")
        axis.tick_params(axis="x", rotation=30)
    else:
        _show_no_data(axis)

    path = output_directory / "attack_distribution.png"
    _save_chart(figure, path)
    generated_files["attack_distribution"] = path

    # 3. Most targeted destination ports
    figure, axis = plt.subplots(figsize=(9, 5))

    ports = [
        str(row.get("destination_port", "Unknown"))
        for row in destination_ports
    ]

    port_counts = [
        _number(row.get("record_count", 0))
        for row in destination_ports
    ]

    if ports:
        axis.bar(ports, port_counts)
        axis.set_title("Top Destination Ports for Malicious Traffic")
        axis.set_xlabel("Destination Port")
        axis.set_ylabel("Number of Records")
    else:
        _show_no_data(axis)

    path = output_directory / "destination_ports.png"
    _save_chart(figure, path)
    generated_files["destination_ports"] = path

    # 4. Attack categories by destination port
    figure, axis = plt.subplots(figsize=(11, 7))

    combinations = [
        (
            str(row.get("actual_label", "Unknown")),
            str(row.get("destination_port", "Unknown")),
            _number(row.get("record_count", 0))
        )
        for row in attack_port_distribution
    ]

    if combinations:
        combinations = list(reversed(combinations))

        labels = [
            f"{attack} (Port {port})"
            for attack, port, count in combinations
        ]

        counts = [
            count
            for attack, port, count in combinations
        ]

        positions = range(len(labels))

        axis.barh(positions, counts)
        axis.set_yticks(list(positions))
        axis.set_yticklabels(labels)
        axis.set_title("Malicious Attack Categories by Destination Port")
        axis.set_xlabel("Number of Malicious Records")
        axis.set_ylabel("Attack Category and Destination Port")
    else:
        _show_no_data(axis)

    path = output_directory / "attack_categories_by_port.png"
    _save_chart(figure, path)
    generated_files["attack_categories_by_port"] = path

    # 5. Average traffic characteristics by attack category
    figure, axes = plt.subplots(3, 1, figsize=(11, 12))

    categories = [
        str(row.get("actual_label", "Unknown"))
        for row in flow_characteristics
    ]

    characteristics = [
        (
            "avg_flow_duration",
            "Average Flow Duration",
            "Average Duration"
        ),
        (
            "avg_flow_bytes_per_s",
            "Average Flow Bytes per Second",
            "Average Bytes per Second"
        ),
        (
            "avg_flow_packets_per_s",
            "Average Flow Packets per Second",
            "Average Packets per Second"
        )
    ]

    for axis, (field, title, y_label) in zip(axes, characteristics):
        values = [
            _number(row.get(field))
            for row in flow_characteristics
        ]

        if categories and any(value != 0 for value in values):
            axis.bar(categories, values)
            axis.set_title(title)
            axis.set_ylabel(y_label)
            axis.tick_params(axis="x", rotation=25)
        else:
            axis.set_title(title)
            _show_no_data(axis)

    path = output_directory / "flow_characteristics.png"
    _save_chart(figure, path)
    generated_files["flow_characteristics"] = path

    # 6. Actual and predicted classification comparison
    figure, axis = plt.subplots(figsize=(7, 5))

    comparison_labels = [
        str(row.get("comparison_result", "Unknown"))
        for row in prediction_comparison
    ]

    comparison_counts = [
        _number(row.get("record_count", 0))
        for row in prediction_comparison
    ]

    if comparison_labels:
        axis.bar(comparison_labels, comparison_counts)
        axis.set_title("Actual versus Predicted Labels")
        axis.set_xlabel("Prediction Result")
        axis.set_ylabel("Number of Records")
    else:
        _show_no_data(axis)

    path = output_directory / "prediction_comparison.png"
    _save_chart(figure, path)
    generated_files["prediction_comparison"] = path

    return generated_files
