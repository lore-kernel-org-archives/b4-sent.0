From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Wed, 16 Dec 2026 10:29:19 +0800
Subject: [PATCH] ALSA: firewire-motu: fix zero-size event cache for
 MIDI-only sessions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-motu-midi-only-event-cache-v1-1-2e0d66e37a15@gmail.com>
X-B4-Tracking: v=1; b=H4sIAH73IWsC/33MwQ7CIBCE4Vdp9uwmQLQHX8V4ADqVNRYMtI2m6
 bsLevf4TybfRgVZUOjcbZSxSpEUa+hDRz7YeAPLUJuMMr02uucpzQtPMgin+HgzVsSZvfUBrGB
 Oyhwd3OioAs+MUV5f/HL9dVncHX5uYns4W8Au2+hDm/7Y7Un7/gFJEY9lsAAAAA==
X-Change-ID: 20261216-motu-midi-only-event-cache-0e25024bebfb
To: Clemens Ladisch <clemens@ladisch.de>, 
 Takashi Sakamoto <o-takashi@sakamocchi.jp>
Cc: Takashi Iwai <tiwai@suse.com>, Maoyi Xie <maoyixie.tju@gmail.com>, 
 Jaroslav Kysela <perex@perex.cz>, linux-sound@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797388159; l=2035;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=KLY2LdWwje8qcZHBfoUNyyr63+t5lRKedv8wqTZLo5c=;
 b=FzgI+tPyDM7DVtdQZRQ+33u+8ZEj0EgF1avPvhrrmVb9yC69xQvAfNkH5j0QPJW9qKT7jjTxK
 VgKO40ny7ChDZcjPPMqllfVCRbhkGcB8UGe3YR+xPsiSS5I8WQAy5Wl
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A MIDI-only open passes a buffer size of zero to
snd_motu_stream_reserve_duplex(), so the event cache gets a size of
zero. kzalloc_objs() returns ZERO_SIZE_PTR, which passes the NULL check.

cache_event_offsets() then writes through ZERO_SIZE_PTR and divides by
zero on the first data block. The kernel oopses. This may be the freeze
reported for the MIDI port of an UltraLite mk3.

Use the default buffer size of amdtp_domain_start() for the cache in
that case. The domain still gets zero.

Noticed during an LLM-assisted review of
snd_motu_stream_reserve_duplex(). Reproduced in a userspace harness that
opens only the MIDI port. Not tested on hardware.

Fixes: e50dfac81f73 ("ALSA: firewire-motu: cache event ticks in source packet header per data block")
Cc: stable@vger.kernel.org
Link: https://github.com/takaswie/linux-firewire-dkms/issues/66
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 sound/firewire/motu/motu-stream.c | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/sound/firewire/motu/motu-stream.c b/sound/firewire/motu/motu-stream.c
index a8e67d12ff2c..56b4dd62459b 100644
--- a/sound/firewire/motu/motu-stream.c
+++ b/sound/firewire/motu/motu-stream.c
@@ -185,6 +185,11 @@ int snd_motu_stream_reserve_duplex(struct snd_motu *motu, unsigned int rate,
 			return err;
 		}
 
+		// A MIDI substream gives no buffer size. Use the same default as
+		// amdtp_domain_start().
+		if (frames_per_buffer == 0)
+			frames_per_buffer = rate / 100 * 3;
+
 		motu->cache.size = motu->tx_stream.syt_interval * frames_per_buffer;
 		motu->cache.event_offsets = kzalloc_objs(*motu->cache.event_offsets,
 							 motu->cache.size);

---
base-commit: e1e553fc1fb67532fe38c48aae9d80851b041b8a
change-id: 20261216-motu-midi-only-event-cache-0e25024bebfb

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

