From: Joonho Lee <mynameisjune111@gmail.com>
Subject: [PATCH v36 00/16] ALSA: virtio: preserve PCM progress and recover
 from late replies
Date: Mon, 21 Dec 2026 10:13:21 +0900
Message-Id: <20261221-fix-virtio-snd-recovery-final-v36-0-7d78a4654466@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/5XOwW4CIRQF0F8xrIsBHswMrvofTRfAvHFoFBoYi
 cbMvwt2URMXtst3czncK8mYPGay21xJwuKzj6Ee0L1tiJtN2CP1Yw2IYKLjnAOd/JkWnxYfaQ4
 jTehiwXSpeTAHKhk3crBKQT+QanwnrA/uH3x8/tz5ZL/QLQ1tDWsyUptMcHOLcjxVdYqJBjwvr
 TD7vMR0uU8sIJr01zW1ThmVqJXuNQIX7n1/NP6wdfFI2pwC8D8PqsfBaJBmVOjwyZO/nmD9S09
 Wb+DaKgvMCqWfPPXgcfHSU9VjfOo4OuZGOz5667reACqGX6/wAQAA
X-Change-ID: 20261113-fix-virtio-snd-recovery-final-401a48b55378
To: Takashi Iwai <tiwai@suse.com>
Cc: corbet@lwn.net, skhan@linuxfoundation.org, rdunlap@infradead.org, 
 perex@perex.cz, mst@redhat.com, jasowangio@gmail.com, eperezma@redhat.com, 
 xuanzhuo@linux.alibaba.com, anton.yakovlev@opensynergy.com, 
 linux-doc@vger.kernel.org, linux-sound@vger.kernel.org, 
 virtualization@lists.linux.dev, Joonho Lee <mynameisjune111@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797815610; l=4611;
 i=mynameisjune111@gmail.com; s=default; h=from:subject:message-id;
 bh=bbeqxDrO52CBrdtO15wvIqQe5+hya3siZcvwD6oJcs8=;
 b=F7HNqccj9sh0z5i6ZzdP3i4YbCoKrURPE2AAY91HsMYQeUtwUJV8Dj5KUg3O3LiHkphKnLZq3
 AVcsBN/kf5hDR7fcAdq8nGf2hpBUu0lHy5+1NB7I+pEFyN/lT0u/dsd
X-Developer-Key: i=mynameisjune111@gmail.com; a=ed25519;
 pk=wqkZdvfcC8g8fDi6f0Y58LlaXIo+ubf6Y/9Lr9yhshc=
X-Endpoint-Received: by B4 Relay for mynameisjune111@gmail.com/default with auth_id=1508
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi Takashi and all,

This revision uses the existing IOCTL1_RESET operation and takes the
proc software parameter snapshot under the stream lock. Thanks for
suggesting both changes.

Patches 1-6 cover PCM core changes. Patch 7 adds a virtqueue mapping
option for drivers that initialize device-writable buffers. Patches
8-13 address ACK failures, queue lifetime and timeout handling. Patch
14 ties PCM recovery to the lifetime of each request. Patch 15 isolates
the capture pause workaround and patch 16 documents the settings.

Compared with v35, RX copies now run outside the queue and stream
locks. A stream that runs out of descriptors keeps its place in the
refill queue. Playback RESET can still return -EBUSY while the device
owns requests. The driver waits for late replies within a bounded
window. A device that never replies still needs a rebind.

On Apple VZ, STOP followed by START could leave capture running without
returning buffers. Detected guests now release on pause and prepare on
resume. The status layout is a separate option.

I built each step on arm64 and tested with QEMU under KASAN and
lockdep. With a stale waiter on an empty RX queue, v35 submitted no
requests. This version submitted 16 and both readers finished. I also
forced the second playback START to fail during linked drain. The first
stream stopped and a second drain on the same handles succeeded after
prepare.

On Apple VZ I tested a USB microphone at 48 kHz with packed capture
status enabled. Both read and mmap capture resumed after pause and
worked after reopening. The status setting must match the backend when
it returns a short buffer. I tested the NOMMU code path on arm64 and
forced SWIOTLB with split and packed rings. I haven't tested native
NOMMU or non-coherent hardware.

Sashiko flagged several of the v35 issues. I used OpenAI Codex to
review those reports, revise the PCM and virtqueue code, run regression
tests and draft the series. The linked failure and stale waiter tests
used instrumented kernels. I did not reproduce every timing report on
hardware.

Thanks, Joonho

---
Joonho Lee (16):
      ALSA: pcm: snapshot software parameters under the stream lock
      ALSA: pcm: preserve pending sync_stop requests during cleanup
      ALSA: pcm: report partial progress without ticking the timer
      ALSA: pcm: let IOCTL1_RESET finish the pointer rebase
      ALSA: pcm: handle a rejected playback START during drain
      ALSA: pcm: allow indirect playback to reuse a pointer snapshot
      virtio_ring: allow bidirectional DMA for writable buffers
      ALSA: virtio: propagate playback submission failures through ACK
      ALSA: virtio: recover PCM state after a failed start
      ALSA: virtio: retain queued messages through device reset
      ALSA: virtio: validate PCM transfer bounds and retain MMU pages
      ALSA: virtio: retain control payloads until completion
      ALSA: virtio: keep control timeouts finite
      ALSA: virtio: serialize PCM recovery and account for returned audio
      ALSA: virtio: reprepare capture on resume for Apple VZ
      docs: describe virtio-sound capture and reset policies

 Documentation/admin-guide/kernel-parameters.txt |   14 +
 Documentation/sound/alsa-configuration.rst      |   48 +
 drivers/virtio/virtio_ring.c                    |   34 +-
 include/linux/virtio.h                          |    2 +
 include/sound/pcm-indirect.h                    |   24 +-
 include/sound/pcm.h                             |   27 +-
 sound/core/oss/pcm_oss.c                        |    2 +-
 sound/core/pcm.c                                |   34 +-
 sound/core/pcm_lib.c                            |   78 +-
 sound/core/pcm_native.c                         |  109 +-
 sound/virtio/virtio_card.c                      |  179 +-
 sound/virtio/virtio_card.h                      |   26 +
 sound/virtio/virtio_ctl_msg.c                   |  461 ++++-
 sound/virtio/virtio_ctl_msg.h                   |   41 +-
 sound/virtio/virtio_kctl.c                      |  109 +-
 sound/virtio/virtio_pcm.c                       |  147 +-
 sound/virtio/virtio_pcm.h                       |  210 +-
 sound/virtio/virtio_pcm_msg.c                   | 1026 +++++++++-
 sound/virtio/virtio_pcm_ops.c                   | 2314 +++++++++++++++++++++--
 19 files changed, 4497 insertions(+), 388 deletions(-)
---
base-commit: efcfa2959d6236d42e12f37349d456c92d97c15e
change-id: 20261113-fix-virtio-snd-recovery-final-401a48b55378

Best regards,
--  
Joonho Lee <mynameisjune111@gmail.com>

