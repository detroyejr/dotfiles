"""Extra goosepaper story providers, registered via the plugin registry.

Imported at package load (see the overlay's postInstall) so the CLI can use
the source types from plain config files.
"""

import datetime

import requests

from goosepaper.story import Story
from goosepaper.storyprovider.storyprovider import StoryProvider
from goosepaper.util import register_story_provider

_UA = {"User-Agent": "goosepaper-digest/0.1 (personal morning paper)"}


class OnThisDayStoryProvider(StoryProvider):
    """Historic events from Wikipedia's "On this day" feed for today's date."""

    def __init__(self, limit=5, section=None):
        self.limit = limit
        self.section = section

    def get_stories(self):
        today = datetime.date.today()
        url = "https://api.wikimedia.org/feed/v1/wikipedia/en/onthisday/events/{:02d}/{:02d}".format(
            today.month, today.day
        )
        try:
            reply = requests.get(url, headers=_UA, timeout=30)
            reply.raise_for_status()
            events = reply.json().get("events", [])
        except Exception as err:
            print("Sad honk :/ on this day failed: " + str(err))
            return []
        stories = []
        for event in events[: self.limit]:
            year = event.get("year")
            text = event.get("text", "")
            if not year or not text:
                continue
            stories.append(
                Story(
                    "On this day in " + str(year),
                    body_html="<p>" + text + "</p>",
                    byline="Wikipedia",
                    date=datetime.datetime(today.year, today.month, today.day),
                    section_title=self.section,
                )
            )
        return stories


class RecentDeathsStoryProvider(StoryProvider):
    """Notable recent deaths from Wikipedia's "Deaths in <month> <year>" page."""

    def __init__(self, limit=6, section=None):
        self.limit = limit
        self.section = section

    def get_stories(self):
        import re

        from bs4 import BeautifulSoup

        today = datetime.date.today()
        url = "https://en.wikipedia.org/api/rest_v1/page/html/Deaths_in_{}_{}".format(
            today.strftime("%B"), today.year
        )
        try:
            reply = requests.get(url, headers=_UA, timeout=30)
            reply.raise_for_status()
        except Exception as err:
            print("Sad honk :/ recent deaths failed: " + str(err))
            return []
        soup = BeautifulSoup(reply.text, "lxml")
        # Year-page entries: "Willie Carr , 76, Scottish footballer ... [ 12 ]"
        entries = []
        for li in soup.select("li"):
            text = re.sub(r"\[\s*\d+\s*\]", "", li.get_text(" ", strip=True))
            text = re.sub(r"\[\s*[a-z]{2}\s*\]", "", text)
            text = re.sub(r"\s+", " ", text).strip()
            if text.startswith("↑"):
                continue
            match = re.match(r"^([^,]{3,80}), \d{1,3},", text)
            if match:
                entries.append(text)
        # newest entries sit at the bottom of the page; they all go into a
        # single chapter, one per day
        if not entries:
            return []
        shown = entries[-(self.limit) :]
        body = "<ul>" + "".join("<li>" + text + "</li>" for text in reversed(shown)) + "</ul>"
        return [
            Story(
                today.strftime("%B %-d, %Y"),
                body_html=body,
                byline="Wikipedia obituaries",
                date=datetime.datetime(today.year, today.month, today.day),
                section_title=self.section,
            )
        ]


register_story_provider(
    "onthisday",
    OnThisDayStoryProvider,
    required=set(),
    optional={"limit", "section"},
)

register_story_provider(
    "onthisday",
    OnThisDayStoryProvider,
    required=set(),
    optional={"limit", "section"},
)

register_story_provider(
    "recentdeaths",
    RecentDeathsStoryProvider,
    required=set(),
    optional={"limit", "section"},
)
