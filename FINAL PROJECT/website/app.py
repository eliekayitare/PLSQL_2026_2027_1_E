"""Local entry point for the FindBack website."""

from findback import create_app

app = create_app()

if __name__ == "__main__":
    app.run(debug=True)
