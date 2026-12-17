From: Bin Luo <luob87709@gmail.com>
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH v4 0/2] ALSA: aloop: Fix format mismatch bypass via
 paused/suspended capture
Date: Thu, 17 Dec 2026 16:18:38 +0800
Message-ID: <20261217081838.453-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797495518; l=1814;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=eVFeLO0SWfO12DVMdZUGgGmhTdCatszM8eemdrA5AQk=;
 b=I+IV1OxHlaWHbqHOzUxWfBSHAUmT5aLht1x2HVbKqqRX9sG9foByDoqh8AyV1Heuty9zquVSk
 4QhOwmmlUzIA38L9B7wU564cYbdhoqijpPSrsqPFkBwOL0JkWsfYQ2K
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes a kernel panic in snd-aloop where a paused or suspended
capture stream bypasses format compatibility checks when playback starts
with incompatible parameters, as well as the locking and linked-group
hazards when stopping the mismatched capture stream.

Changes in v4 (addressing all 5 Sashiko AI review items on v3):
- Split into a 2-patch series adding snd_pcm_stop_single() in ALSA PCM
  core (matching snd_pcm_drain_done()), so loopback_stop_capture_work()
  stops only the mismatched capture substream without disturbing linked
  playback/OPEN peers or dropping self_group.lock under group->lock
  contention.
- Check cruntime->suspended_state (RUNNING or PAUSED) when matching
  SNDRV_PCM_STATE_SUSPENDED so suspended PREPARED/XRUN capture streams
  are not forced into DRAINING.
- Schedule stop_capture_work on err >= 0 (instead of !err) so delayed
  global snd_timer_start() returning 1 does not skip stopping capture.
- Fix the Fixes: trailer to reference commit 826af7fa62e3 ("ALSA: aloop:
  Fix racy access at PCM trigger").

Changes in v3:
- Defer stopping mismatched capture to cable->stop_capture_work taking
  pcm_stream_lock_irq(); return -EIO on mismatched capture PAUSE_RELEASE
  and RESUME; guard ops->stop() on was_active and clear stale bits on
  prepare/hw_free/close.

Changes in v2:
- Replace cable->running ^ cable->pause with cable->running & ~cable->pause
  and add copy_play_buf() mismatch guard.

Bin Luo (2):
  ALSA: pcm: Add snd_pcm_stop_single()
  ALSA: aloop: Fix format mismatch bypass via paused/suspended capture

 include/sound/pcm.h     |   2 +
 sound/core/pcm_native.c |  21 ++++-
 sound/drivers/aloop.c   | 197 ++++++++++++++++++++++++++++++++++------
 3 files changed, 191 insertions(+), 29 deletions(-)

-- 
2.43.0


