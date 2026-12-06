From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Sun, 06 Dec 2026 18:30:57 +0800
Subject: [PATCH v5 3/3] ALSA: oxfw: bound the stream format entries to the
 response length
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-firewire-avc-bounds-v5-3-90b1f7e5ac3d@gmail.com>
References: <20261206-firewire-avc-bounds-v5-0-90b1f7e5ac3d@gmail.com>
In-Reply-To: <20261206-firewire-avc-bounds-v5-0-90b1f7e5ac3d@gmail.com>
To: Takashi Sakamoto <o-takashi@sakamocchi.jp>, 
 Clemens Ladisch <clemens@ladisch.de>
Cc: Maoyi Xie <maoyixie.tju@gmail.com>, Takashi Iwai <tiwai@suse.com>, 
 Jaroslav Kysela <perex@perex.cz>, linux-sound@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796553054; l=3138;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=G43bratzKxD8Fle7wcgu3G71WQXx0L2cFomrK9mit4w=;
 b=mYqLU4MqIQArxSi6tYVdfnavUW9aLHdWZm4R/ncCD7JdKmXUajkQ9l/Y4nsZ9MWJ94k4qPhdC
 E7kFb+miGtFBbYl3rVeue7XzRp4ku/8JGynNJCd1wY0rSCVpWe4z7li
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

snd_oxfw_stream_parse_format() takes the number of two-byte entries of
a stream format from format[4] and never sees the length of the
response. A count of 254 or 255 can read past the 512-byte response
buffer. An accepted format is copied into a buffer of the response
length and parsed again later. A count that needs more than that length
reads past the copy.

Add check_and_parse_format(). For an AM824 compound format it returns
-EIO when the entries do not fit into the response. Otherwise it calls
snd_oxfw_stream_parse_format(). Use it for each response from the unit,
at discovery and in snd_oxfw_stream_get_current_formation(). The cached
formats passed this check.

Found with a CodeQL-based static analysis tool. Reproduced in a
userspace harness under AddressSanitizer. Not tested on hardware.

Fixes: 5cd1d3f47a63 ("ALSA: oxfw: Change the way to make PCM rules/constraints")
Fixes: 3c96101f1900 ("ALSA: oxfw: Add proc interface for debugging purpose")
Suggested-by: Takashi Sakamoto <o-takashi@sakamocchi.jp>
Cc: stable@vger.kernel.org
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.

v5: Keep one parser and check the length in a wrapper, as Sashiko
suggested.
---
 sound/firewire/oxfw/oxfw-stream.c | 18 +++++++++++++++---
 1 file changed, 15 insertions(+), 3 deletions(-)

diff --git a/sound/firewire/oxfw/oxfw-stream.c b/sound/firewire/oxfw/oxfw-stream.c
index 5e36d7153a7b..ab17e4f81610 100644
--- a/sound/firewire/oxfw/oxfw-stream.c
+++ b/sound/firewire/oxfw/oxfw-stream.c
@@ -484,6 +484,18 @@ void snd_oxfw_stream_update_duplex(struct snd_oxfw *oxfw)
 	}
 }
 
+/* Check the format in a response from the unit before it is parsed. */
+static int check_and_parse_format(const u8 *format, unsigned int len,
+				  struct snd_oxfw_stream_formation *formation)
+{
+	/* The entries of AM824 compound should be within the response. */
+	if (format[0] == 0x90 && format[1] == 0x40 &&
+	    (len < 5 || len < 5 + format[4] * 2))
+		return -EIO;
+
+	return snd_oxfw_stream_parse_format(format, formation);
+}
+
 int snd_oxfw_stream_get_current_formation(struct snd_oxfw *oxfw,
 				enum avc_general_plug_dir dir,
 				struct snd_oxfw_stream_formation *formation)
@@ -504,7 +516,7 @@ int snd_oxfw_stream_get_current_formation(struct snd_oxfw *oxfw,
 			if (len < 3)
 				err = -EIO;
 			else
-				err = snd_oxfw_stream_parse_format(format, formation);
+				err = check_and_parse_format(format, len, formation);
 		}
 
 		kfree(format);
@@ -664,7 +676,7 @@ assume_stream_formats(struct snd_oxfw *oxfw, enum avc_general_plug_dir dir,
 
 	/* parse and set stream format */
 	eid = 0;
-	err = snd_oxfw_stream_parse_format(buf, &formation);
+	err = check_and_parse_format(buf, *len, &formation);
 	if (err < 0)
 		goto end;
 
@@ -746,7 +758,7 @@ static int fill_stream_formats(struct snd_oxfw *oxfw,
 		}
 
 		/* parse and set stream format */
-		err = snd_oxfw_stream_parse_format(buf, &dummy);
+		err = check_and_parse_format(buf, len, &dummy);
 		if (err < 0)
 			break;
 

-- 
2.34.1

