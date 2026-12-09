From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Wed, 09 Dec 2026 15:37:11 +0800
Subject: [PATCH v7 2/3] ALSA: bebob: bound the stream format entries to the
 response length
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-firewire-avc-bounds-v7-2-f7676b006292@gmail.com>
References: <20261209-firewire-avc-bounds-v7-0-f7676b006292@gmail.com>
In-Reply-To: <20261209-firewire-avc-bounds-v7-0-f7676b006292@gmail.com>
To: Takashi Sakamoto <o-takashi@sakamocchi.jp>, 
 Clemens Ladisch <clemens@ladisch.de>
Cc: Takashi Iwai <tiwai@suse.com>, Jaroslav Kysela <perex@perex.cz>, 
 Maoyi Xie <maoyixie.tju@gmail.com>, linux-sound@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796801829; l=1768;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=FI3UaQxPm1j+y1X05gLmR8S2CRl9G6b40n6xN/OzDD0=;
 b=YvG2i+HxI9V7eH5nXPw4AOggYAY4nv7rie+0rixbpgayiNjfRH6hnoMrNCPKI7sSel52uEQVf
 oTFlNlY/z+dAfS8G4cPsD19KqeKidq8IZx+utxfGwua0gCQU+cb+vXq
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

parse_stream_formation() takes the number of two-byte entries of a
stream format from buf[4]. It ignores its len argument. A count of 62
or more can read past the 128-byte buffer. A smaller count can still
read bytes that are not part of the response.

Return -EIO when the response ends before the entry count or when the
entries do not fit into it.

Found with a CodeQL-based static analysis tool. Reproduced in a
userspace harness under AddressSanitizer. Not tested on hardware.

Fixes: eb7b3a056cd8 ("ALSA: bebob: Add commands and connections/streams management")
Cc: stable@vger.kernel.org
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.

v7: No change.
---
 sound/firewire/bebob/bebob_stream.c | 8 ++++++++
 1 file changed, 8 insertions(+)

diff --git a/sound/firewire/bebob/bebob_stream.c b/sound/firewire/bebob/bebob_stream.c
index 5850357cb3da..0cf6304028c7 100644
--- a/sound/firewire/bebob/bebob_stream.c
+++ b/sound/firewire/bebob/bebob_stream.c
@@ -714,6 +714,10 @@ parse_stream_formation(u8 *buf, unsigned int len,
 {
 	unsigned int i, e, channels, format;
 
+	/* The response should hold the header and the entry count. */
+	if (len < 5)
+		return -EIO;
+
 	/*
 	 * this module can support a hierarchy combination that:
 	 *  Root:	Audio and Music (0x90)
@@ -730,6 +734,10 @@ parse_stream_formation(u8 *buf, unsigned int len,
 	if (i == ARRAY_SIZE(bridgeco_freq_table))
 		return -ENOSYS;
 
+	/* The entries should be within the response. */
+	if (len < 5 + buf[4] * 2)
+		return -EIO;
+
 	/* Avoid double count by different entries for the same rate. */
 	memset(&formation[i], 0, sizeof(struct snd_bebob_stream_formation));
 

-- 
2.34.1

