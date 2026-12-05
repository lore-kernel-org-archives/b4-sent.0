From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Sun, 06 Dec 2026 01:14:05 +0800
Subject: [PATCH v4 3/3] ALSA: oxfw: bound the stream format entries to the
 response length
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-firewire-avc-bounds-v4-3-d90e91e0088e@gmail.com>
References: <20261206-firewire-avc-bounds-v4-0-d90e91e0088e@gmail.com>
In-Reply-To: <20261206-firewire-avc-bounds-v4-0-d90e91e0088e@gmail.com>
To: Takashi Sakamoto <o-takashi@sakamocchi.jp>, 
 Clemens Ladisch <clemens@ladisch.de>
Cc: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Maoyi Xie <maoyixie.tju@gmail.com>, linux-sound@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796490842; l=4913;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=SNCRGVF9gq/hUwwnlk0kEFgmLBlVGZBEPLIM90cTVS0=;
 b=ujygPlVA+Q3kB9M4vwd1CzLFopXQQWoN009Ig2v3HXDN8Ir/X1fu26MFmtcMqA26tZdf0HgI3
 uauc9iQrpcABEA0xN616pRk261V+70ZQZnBCgEogp/9QgKQWWauksuL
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

Split the parser in two. check_and_parse_format() keeps the format
checks and returns -EIO when the entries do not fit into the response.
It parses each response from the unit, at discovery and in
snd_oxfw_stream_get_current_formation(). snd_oxfw_stream_parse_format()
only parses the cached formats, which passed these checks.

Found with a CodeQL-based static analysis tool. Reproduced in a
userspace harness under AddressSanitizer. Not tested on hardware.

Fixes: 5cd1d3f47a63 ("ALSA: oxfw: Change the way to make PCM rules/constraints")
Fixes: 3c96101f1900 ("ALSA: oxfw: Add proc interface for debugging purpose")
Suggested-by: Takashi Sakamoto <o-takashi@sakamocchi.jp>
Cc: stable@vger.kernel.org
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.

v4: Split the parser. This patch replaces patches 3 and 4 of v3.
snd_oxfw_stream_get_current_formation() still checks each new response
it reads from the unit, now with the length check too.
---
 sound/firewire/oxfw/oxfw-stream.c | 47 ++++++++++++++++++++++++++++++++++-----
 1 file changed, 42 insertions(+), 5 deletions(-)

diff --git a/sound/firewire/oxfw/oxfw-stream.c b/sound/firewire/oxfw/oxfw-stream.c
index 5e36d7153a7b..cc61ad1ee307 100644
--- a/sound/firewire/oxfw/oxfw-stream.c
+++ b/sound/firewire/oxfw/oxfw-stream.c
@@ -484,6 +484,9 @@ void snd_oxfw_stream_update_duplex(struct snd_oxfw *oxfw)
 	}
 }
 
+static int check_and_parse_format(const u8 *format, unsigned int len,
+				  struct snd_oxfw_stream_formation *formation);
+
 int snd_oxfw_stream_get_current_formation(struct snd_oxfw *oxfw,
 				enum avc_general_plug_dir dir,
 				struct snd_oxfw_stream_formation *formation)
@@ -504,7 +507,7 @@ int snd_oxfw_stream_get_current_formation(struct snd_oxfw *oxfw,
 			if (len < 3)
 				err = -EIO;
 			else
-				err = snd_oxfw_stream_parse_format(format, formation);
+				err = check_and_parse_format(format, len, formation);
 		}
 
 		kfree(format);
@@ -548,8 +551,8 @@ int snd_oxfw_stream_get_current_formation(struct snd_oxfw *oxfw,
  * in AV/C Stream Format Information Specification 1.1 (Apr 2005, 1394TA)
  * Also 'Clause 12 AM824 sequence adaption layers' in IEC 61883-6:2005
  */
-int snd_oxfw_stream_parse_format(const u8 *format,
-				 struct snd_oxfw_stream_formation *formation)
+static int check_and_parse_format(const u8 *format, unsigned int len,
+				  struct snd_oxfw_stream_formation *formation)
 {
 	unsigned int i, e, channels, type;
 
@@ -563,6 +566,10 @@ int snd_oxfw_stream_parse_format(const u8 *format,
 	if ((format[0] != 0x90) || (format[1] != 0x40))
 		return -ENXIO;
 
+	/* The entries should be within the response. */
+	if (len < 5 || len < 5 + format[4] * 2)
+		return -EIO;
+
 	/* check the sampling rate */
 	for (i = 0; i < ARRAY_SIZE(avc_stream_rate_table); i++) {
 		if (format[2] == avc_stream_rate_table[i])
@@ -624,6 +631,36 @@ int snd_oxfw_stream_parse_format(const u8 *format,
 	return 0;
 }
 
+/* The cached formats were checked by check_and_parse_format(). */
+int snd_oxfw_stream_parse_format(const u8 *format,
+				 struct snd_oxfw_stream_formation *formation)
+{
+	unsigned int i, e, channels, type;
+
+	memset(formation, 0, sizeof(struct snd_oxfw_stream_formation));
+
+	for (i = 0; i < ARRAY_SIZE(avc_stream_rate_table); i++) {
+		if (format[2] == avc_stream_rate_table[i])
+			break;
+	}
+	if (i == ARRAY_SIZE(avc_stream_rate_table))
+		return -ENXIO;
+
+	formation->rate = oxfw_rate_table[i];
+
+	for (e = 0; e < format[4]; e++) {
+		channels = format[5 + e * 2];
+		type = format[6 + e * 2];
+
+		if (type == 0x00 || type == 0x06)
+			formation->pcm += channels;
+		else if (type == 0x0d)
+			formation->midi = channels;
+	}
+
+	return 0;
+}
+
 static int
 assume_stream_formats(struct snd_oxfw *oxfw, enum avc_general_plug_dir dir,
 		      unsigned int pid, u8 *buf, unsigned int *len,
@@ -664,7 +701,7 @@ assume_stream_formats(struct snd_oxfw *oxfw, enum avc_general_plug_dir dir,
 
 	/* parse and set stream format */
 	eid = 0;
-	err = snd_oxfw_stream_parse_format(buf, &formation);
+	err = check_and_parse_format(buf, *len, &formation);
 	if (err < 0)
 		goto end;
 
@@ -746,7 +783,7 @@ static int fill_stream_formats(struct snd_oxfw *oxfw,
 		}
 
 		/* parse and set stream format */
-		err = snd_oxfw_stream_parse_format(buf, &dummy);
+		err = check_and_parse_format(buf, len, &dummy);
 		if (err < 0)
 			break;
 

-- 
2.34.1

