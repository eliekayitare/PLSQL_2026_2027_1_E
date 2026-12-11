from app import create_app


def test_health_endpoint():
    response = create_app().test_client().get("/api/health")
    assert response.status_code == 200
    assert response.json == {"status": "ok", "service": "hehe-rwanda-api"}
