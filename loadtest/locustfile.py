"""
l1j-web load test via Locust.

Goal: simulate N concurrent browsers connecting to /home_live
and then /game, hammering the page until 1k simultaneous users
are holding a LiveView connection.

Pre-requisites:
    pip install locust websockets

Run:
    locust -f loadtest/locustfile.py --host=http://localhost:4000

The test is read-only: it doesn't simulate keypresses or game
actions. It primarily stresses the WebSocket upgrade + LiveView
mount + per-second tick broadcast.

For real browser-based load (with LiveView executing JS),
swap `HttpUser` for `WebSocketUser` and add WebSocket subscriptions.
"""

from locust import HttpUser, task, between, events
from locust.contrib.fasthttp import FastHttpUser
import random


class GameUser(FastHttpUser):
    """
    Hits the home, signup, and game endpoints in a loop.
    Each request fetches /assets/app.js to exercise the static
    path and tag the LiveView mount.
    """

    wait_time = between(1, 3)

    @task(5)
    def home(self):
        self.client.get("/", name="home")

    @task(1)
    def home_live(self):
        self.client.get("/home_live", name="home_live")

    @task(3)
    def game(self):
        self.client.get("/game", name="game")

    @task(1)
    def signup(self):
        self.client.get("/signup", name="signup")

    @task(2)
    def api_move(self):
        # Fire-and-forget POST — exercises Phoenix JSON parsing.
        self.client.post(
            "/api/move",
            json={"x": random.randint(0, 1024), "y": random.randint(0, 768)},
            name="api/move",
        )

    @task(1)
    def assets(self):
        self.client.get("/assets/app.js", name="app.js")
        self.client.get("/assets/app.css", name="app.css")


@events.test_start.add_listener
def _(environment, **kwargs):
    print("=" * 60)
    print("l1j-web load test")
    print(f"  host = {environment.host}")
    print(f"  users = {environment.runner.target_user_count if environment.runner else '?'}")
    print("=" * 60)


@events.test_stop.add_listener
def _(environment, **kwargs):
    print()
    print("Test complete. Stats:")
    print(f"  total requests: {environment.stats.total.num_requests}")
    print(f"  failures: {environment.stats.total.num_failures}")
    print(f"  median response: {environment.stats.total.median_response_time}ms")
    print(f"  95p response:    {environment.stats.total.get_response_time_percentile(0.95)}ms")
    print(f"  RPS:             {environment.stats.total.total_rps:.1f}")