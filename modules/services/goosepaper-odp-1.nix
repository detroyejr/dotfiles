{ ... }:
{
  services.goosepaper = {
    schedule = "*-*-* 07:30:00";
    vhost = "goosepaper.odp-1";
    syncTargets = [ "detroyejr@odp-5:/var/lib/bookorbit/daily-papers" ];
    curation.sections = [
      "Reads"
      "Tech"
      "Theology"
    ];
    feedTokenSecret = "goosepaper/freshrssToken";
    settings = {
      paper = {
        title = "Morning Paper";
        style = "FifthAvenue";
        font_size = 12;
        datetime_format = "%B %d, %Y";
        table_of_contents = true;
      };
      sources = [
        # FreshRSS output feeds, last 24h — one unread-only and one
        # read-state source per category (disjoint, same section, so they
        # merge into one paper section). Token substituted at runtime
        # from sops — never committed.
        {
          type = "rss";
          url = "https://freshrss.odp-1/i/?a=rss&get=c_12&user=admin&token=@FRESHRSS_TOKEN@&state=2";
          section = "Today";
          limit = 8;
          byline = "all";
          body_source = "content";
          prefer_feed_title = true;
        }
        {
          type = "comic";
          comic_type = "xkcd";
          section = "Today";
        }
        {
          type = "rss";
          url = "https://freshrss.odp-1/i/?a=rss&get=c_2&user=admin&token=@FRESHRSS_TOKEN@&state=2";
          since_days_ago = 1;
          section = "Tech";
          limit = 10;
          byline = "all";
          body_source = "auto";
          prefer_feed_title = true;
        }
        {
          type = "rss";
          url = "https://freshrss.odp-1/i/?a=rss&get=c_2&user=admin&token=@FRESHRSS_TOKEN@&state=1";
          since_days_ago = 1;
          section = "Tech";
          limit = 10;
          byline = "all";
          body_source = "auto";
          prefer_feed_title = true;
        }
        {
          type = "rss";
          url = "https://freshrss.odp-1/i/?a=rss&get=c_4&user=admin&token=@FRESHRSS_TOKEN@&state=2";
          since_days_ago = 1;
          section = "Theology";
          limit = 6;
          byline = "all";
          body_source = "content";
          prefer_feed_title = true;
        }
        {
          type = "rss";
          url = "https://freshrss.odp-1/i/?a=rss&get=c_4&user=admin&token=@FRESHRSS_TOKEN@&state=1";
          since_days_ago = 1;
          section = "Theology";
          limit = 6;
          byline = "all";
          body_source = "content";
          prefer_feed_title = true;
        }
        {
          type = "rss";
          url = "https://freshrss.odp-1/i/?a=rss&get=c_15&user=admin&token=@FRESHRSS_TOKEN@&state=2";
          since_days_ago = 1;
          section = "Style";
          limit = 6;
          byline = "all";
          body_source = "auto";
          prefer_feed_title = true;
        }
        {
          type = "rss";
          url = "https://freshrss.odp-1/i/?a=rss&get=c_15&user=admin&token=@FRESHRSS_TOKEN@&state=1";
          since_days_ago = 1;
          section = "Style";
          limit = 6;
          byline = "all";
          body_source = "auto";
          prefer_feed_title = true;
        }
        {
          type = "rss";
          url = "https://freshrss.odp-1/i/?a=rss&get=c_8&user=admin&token=@FRESHRSS_TOKEN@&state=2";
          since_days_ago = 1;
          section = "Reads";
          limit = 8;
          byline = "all";
          body_source = "auto";
          prefer_feed_title = true;
        }
        {
          type = "rss";
          url = "https://freshrss.odp-1/i/?a=rss&get=c_8&user=admin&token=@FRESHRSS_TOKEN@&state=1";
          since_days_ago = 1;
          section = "Reads";
          limit = 8;
          byline = "all";
          body_source = "auto";
          prefer_feed_title = true;
        }
        {
          type = "rss";
          url = "https://freshrss.odp-1/i/?a=rss&get=c_13&user=admin&token=@FRESHRSS_TOKEN@&state=2";
          since_days_ago = 7;
          section = "Releases";
          limit = 10;
          byline = "all";
          body_source = "content";
          prefer_feed_title = true;
        }
        {
          type = "rss";
          url = "https://freshrss.odp-1/i/?a=rss&get=c_13&user=admin&token=@FRESHRSS_TOKEN@&state=1";
          since_days_ago = 7;
          section = "Releases";
          limit = 10;
          byline = "all";
          body_source = "content";
          prefer_feed_title = true;
        }
      ];
    };
  };
}
