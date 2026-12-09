From: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
Date: Wed, 09 Dec 2026 12:34:45 +0800
Subject: [PATCH RFC 1/3] ALSA: usb-audio: report mixer resolution in procfs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-sound-rfc-v1-1-da82e842da35@linux.dev>
References: <20261209-sound-rfc-v1-0-da82e842da35@linux.dev>
In-Reply-To: <20261209-sound-rfc-v1-0-da82e842da35@linux.dev>
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-doc@vger.kernel.org, zhanjun@uniontech.com, kernel@uniontech.com, 
 Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796790887; l=1271;
 i=cryolitia.pukngae@linux.dev; s=20260401; h=from:subject:message-id;
 bh=w1oIH9lGzFi3XNAK27tVBCcf0aS1duukjDZpHwGOjOM=;
 b=eMtEM4kRb3yd/+4Tpw7bXhGr9PPCIe1RXrJG+o0SIOemXkN0oWBOTBwsfprC71aAmkA6pcM5H
 VPepZI7ElRxAz7Q70ORrgd+CVoaASwPEm3PKmjjIWGGe8F+QR+oYggi
X-Developer-Key: i=cryolitia.pukngae@linux.dev; a=ed25519;
 pk=kF6wBkp7j9167keuk8Q9RvPgMRPuHlJztbLy0vbJ3K0=
X-Endpoint-Received: by B4 Relay for cryolitia.pukngae@linux.dev/20260401 with auth_id=712
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The usbmixer proc file reports the minimum and maximum values of each
mixer control, but not its resolution. This makes it difficult to work
out which raw USB volume value corresponds to a given ALSA mixer step.

Include the resolution in the range dump to help diagnose devices with
broken mixer volume ranges.

Assisted-by: Codex:gpt-6.2
Signed-off-by: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
---
 sound/usb/mixer.c | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/sound/usb/mixer.c b/sound/usb/mixer.c
index bc1bdd5c43f5..5cb16cf150bf 100644
--- a/sound/usb/mixer.c
+++ b/sound/usb/mixer.c
@@ -3731,8 +3731,10 @@ static void snd_usb_mixer_dump_cval(struct snd_info_buffer *buffer,
 			    "channels=%i, type=\"%s\"\n", cval->head.id,
 			    cval->control, cval->cmask, cval->channels,
 			    val_types[cval->val_type]);
-	snd_iprintf(buffer, "    Volume: min=%i, max=%i, dBmin=%i, dBmax=%i\n",
-			    cval->min, cval->max, cval->dBmin, cval->dBmax);
+	snd_iprintf(buffer,
+		    "    Volume: min=%i, max=%i, dBmin=%i, dBmax=%i, res=%i\n",
+			    cval->min, cval->max, cval->dBmin, cval->dBmax,
+			    cval->res);
 }
 
 static void snd_usb_mixer_proc_read(struct snd_info_entry *entry,

-- 
2.56.1

