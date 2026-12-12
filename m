From: Joonho Lee <mynameisjune111@gmail.com>
Subject: [PATCH v35 00/16] ALSA: virtio: preserve PCM progress
Date: Sat, 12 Dec 2026 22:42:09 +0900
Message-Id: <20261212-fix-virtio-snd-recovery-final-v35-0-01f61ec0cdbd@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/5XOwU4DIRQF0F9pWPsa4IEzdOV/GBfAvHYwLRiYk
 jbN/HuhLjRxoS7fzeVwb6xQDlTYbnNjmWooIcV2oH7aMD/beCAIUwuY5PJZCIGwDxeoIS8hQYk
 TZPKpUr62PNojKC6sGp3WOIysGR+Z2oPHB69vn3c5u3fyS0d7w9lC4LKNfu5RSeem7lOGSJelF
 +ZQlpSvj4kVZZf+uqbVgYMio81gCIX0L4eTDcetTyfW51TE/3nYPIHWoLKTJk8/PPXlST786qn
 mjcI47ZA7qc13b13XO/XX3g2gAQAA
X-Change-ID: 20261113-fix-virtio-snd-recovery-final-401a48b55378
To: linux-sound@vger.kernel.org, 
 Anton Yakovlev <anton.yakovlev@opensynergy.com>, 
 Matias Ezequiel Vara Larsen <mvaralar@redhat.com>
Cc: tiwai@suse.com, perex@perex.cz, mst@redhat.com, 
 virtualization@lists.linux.dev, linux-kernel@vger.kernel.org, 
 corbet@lwn.net, skhan@linuxfoundation.org, rdunlap@infradead.org, 
 linux-doc@vger.kernel.org, Takashi Iwai <tiwai@suse.de>, 
 Joonho Lee <mynameisjune111@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797082948; l=4887;
 i=mynameisjune111@gmail.com; s=default; h=from:subject:message-id;
 bh=T6S+kRj1GPeNSOqeXqwRzSWnQEcvCNFWBRN2TgHAd0g=;
 b=w7+OnSWvzgnJ5TkU7AUZ4ULYBFd4DmTwZB1MNCEgZybrAwAoLJjh/6AzChqYtQzssZJoL96IO
 Lq1jwrncrQcC1lVy1wJpKEDZKJkZok1HDhVP75KIPBTZDFKH1nLxsl5
X-Developer-Key: i=mynameisjune111@gmail.com; a=ed25519;
 pk=wqkZdvfcC8g8fDi6f0Y58LlaXIo+ubf6Y/9Lr9yhshc=
X-Endpoint-Received: by B4 Relay for mynameisjune111@gmail.com/default with auth_id=1508
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This revision rebases v34 on sound.git for-next at
efcfa2959d6236d42e12f37349d456c92d97c15e, including Yuho Choi's
reset-before-cancel change. It keeps the queue lifetime work around that
ordering and folds the confirmed v34 review fixes into their introducing
patches.

Patches 1-3 add the ALSA core helpers for partial progress and RESET.
Patches 4-9 handle virtio-snd PCM and control request ownership. Patches
10-12 implement staged capture and keep RELEASE/reprepare on PAUSE as an
opt-in option. Patches 13-16 handle playback progress and late control
replies. The period-work priority change is left out after loaded QEMU
runs showed no stable benefit.

The new capture path gives a stream with no RX request a turn on a small
shared virtqueue and starts a new empty-completion window after native
PAUSE. It uses request-owned DMA pages. Playback RESET returns -EBUSY
while TX still owns buffer pages; userspace can retry when TX completes.
The previous path returned success and the next write hit XRUN in the
forced QEMU test.

All 16 patches apply and build in order on the stated base with ARM64
W=1 for ALSA core, OSS and virtio-snd. The final-tree ARM64 QEMU Image
passed 14 normal-IRQ cases covering 2/3 capture streams, RW/MMAP,
late START, STOP/reopen and full-ring reads. After native PAUSE, the
first new empty RX completion is accepted despite old in-flight audio;
a later empty completion after new audio reports XRUN. KASAN and lockdep
cover timeout, unbind/rebind and 60-second PM freeze/restore. A kprobe
read a late PCM_INFO response SG after its caller returned -ETIMEDOUT;
playback and capture recovered without a KASAN report.

With VZ and the built-in microphone, 70-second RW and MMAP recordings
and their three-second reopens contained nonzero audio in each of the
73 measured seconds. Two earlier MMAP runs ended without a reopen result;
five paired v34/v35 quick runs each passed, leaving the cause unclear.
On VZ, native PAUSE resume failed in both v34 and this revision (MMAP
stalled; RW returned -EIO). The opt-in PAUSE path passed its short test.
In an AirPods run, macOS reported loss of the Bluetooth input route
during recording.

The QEMU tests use synthetic audio. Real NOMMU and noncoherent DMA
hardware and 32-bit jiffies wrap remain untested. ALSA core's linked
playback DRAIN START-error return/rollback policy is a separate issue.

AI coding assistants helped with analysis, patch assembly and test
harnesses.

---
Joonho Lee (16):
      ALSA: pcm: mark stop-threshold accesses for capture policy sampling
      ALSA: pcm: report partial progress under the stream lock
      ALSA: pcm: add an optional reset operation under the stream lock
      ALSA: virtio: propagate playback send failures through ACK
      ALSA: virtio: Recover PCM state after a failed start
      ALSA: virtio: Retain queued messages through device reset
      ALSA: virtio: bound PCM transfers and retain DMA buffers
      ALSA: virtio: Keep control payloads alive through DMA completion
      ALSA: virtio: bound control message timeouts
      ALSA: virtio: use request-owned capture and serialize recovery
      ALSA: virtio: add opt-in capture pause by release and reprepare
      docs: describe virtio-sound capture options
      ALSA: virtio: reject invalid playback completions
      ALSA: pcm: add an explicit application pointer to indirect playback transfer
      ALSA: virtio: preserve playback progress across pause and buffer access
      ALSA: virtio: settle PCM control state from late replies

 Documentation/admin-guide/kernel-parameters.txt |   14 +
 Documentation/sound/alsa-configuration.rst      |   37 +
 include/sound/pcm-indirect.h                    |   24 +-
 include/sound/pcm.h                             |   34 +-
 sound/core/oss/pcm_oss.c                        |    2 +-
 sound/core/pcm.c                                |    3 +-
 sound/core/pcm_lib.c                            |   74 +-
 sound/core/pcm_native.c                         |   68 +-
 sound/virtio/virtio_card.c                      |  173 +-
 sound/virtio/virtio_card.h                      |   16 +
 sound/virtio/virtio_ctl_msg.c                   |  461 ++++-
 sound/virtio/virtio_ctl_msg.h                   |   41 +-
 sound/virtio/virtio_kctl.c                      |  109 +-
 sound/virtio/virtio_pcm.c                       |  110 +-
 sound/virtio/virtio_pcm.h                       |  197 +-
 sound/virtio/virtio_pcm_msg.c                   | 1012 +++++++++-
 sound/virtio/virtio_pcm_ops.c                   | 2258 +++++++++++++++++++++--
 17 files changed, 4268 insertions(+), 365 deletions(-)
---
base-commit: efcfa2959d6236d42e12f37349d456c92d97c15e
change-id: 20261113-fix-virtio-snd-recovery-final-401a48b55378

Best regards,
--  
Joonho Lee <mynameisjune111@gmail.com>

