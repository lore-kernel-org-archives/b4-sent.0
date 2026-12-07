From: Joonho Lee <mynameisjune111@gmail.com>
Subject: [PATCH v34 00/16] ALSA: virtio: preserve PCM progress
Date: Mon, 07 Dec 2026 11:34:00 +0900
Message-Id: <20261207-fix-virtio-snd-recovery-final-v34-0-819b5b30b259@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/5WOMQ7CMAxFr4IyY9TUKVAm7oEY0tRQI0iQUyIQ6
 t1JYGGE8T99P/+niiRMUW1mTyWUOHLwOaCZz5QbrD8ScJ+Bqqt6qbVGOPAdEsvIAaLvQciFRPL
 I3NszmEpbs+6aBldrlR1XoXzwfrDbf3K8dSdyY5GWRmcjQSfWu6GgGG7ZeggCnu5jKQwcxyCP9
 8SEdTH9uibXoQJDbdOuWkJdu+3xYvm8cOGiypyE+J8Ps0+jbdHYviFH375pml4MedTXUAEAAA=
 =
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796610869; l=3405;
 i=mynameisjune111@gmail.com; s=default; h=from:subject:message-id;
 bh=H4+Fwi1cunQZqk1O6uHF/oviDcU71hGHdfGUzbB+dGg=;
 b=9DFe5ZxyIHV2s1AIRpnwonPr/lPmn5Hy+t1f+0NSLtBqfF/ZZfdwITZ9q9W95IdVkjTUf4Po+
 Ud41Y3DvVmTA1kmVcZgbsDtKNDTH4wV4788jnMJusaYQwYF1LTM5Wob
X-Developer-Key: i=mynameisjune111@gmail.com; a=ed25519;
 pk=wqkZdvfcC8g8fDi6f0Y58LlaXIo+ubf6Y/9Lr9yhshc=
X-Endpoint-Received: by B4 Relay for mynameisjune111@gmail.com/default with auth_id=1508
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series keeps capture and playback accounting consistent across
short transfers, PCM control failures and recovery.

v34 drops the prepare_complete callback and the linked-buffer locking
patch. The latter is covered by bedefcbb8a08 on sound.git for-next.
Virtio-snd handles prepare failures in the driver.

I tested linked duplex with JACK2 on ARM64 QEMU. Start and stop worked.
With a playback re-prepare error injected before START, capture started
briefly and ALSA stopped it when playback rejected START. JACK received
-EPIPE. Relaunching JACK on the same VM restored capture and playback.

I also tested RW and MMAP with a physical microphone on macOS VZ.
First open and reopen captured audio on all four boots. The first
second of each initial capture was silent. No START timeout occurred.

v33: https://lore.kernel.org/linux-sound/20261113-fix-virtio-snd-recovery-final-v33-0-13a934ad5ece@gmail.com/
Prepare rollback: https://lore.kernel.org/linux-sound/87pkvhtq07.wl-tiwai@suse.de/

Assisted-by: LLM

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
      ALSA: virtio: wait through signals for PCM teardown
      ALSA: virtio: use request-owned capture and serialize recovery
      ALSA: virtio: prioritize capture period work
      docs: describe virtio-sound capture options
      ALSA: virtio: reject invalid playback completions
      ALSA: pcm: add an explicit application pointer to indirect playback transfer
      ALSA: virtio: preserve playback progress across pause and buffer access
      ALSA: virtio: settle PCM control state from late replies

 Documentation/admin-guide/kernel-parameters.txt |   14 +
 Documentation/sound/alsa-configuration.rst      |   36 +
 include/sound/pcm-indirect.h                    |   24 +-
 include/sound/pcm.h                             |   22 +
 sound/core/oss/pcm_oss.c                        |    2 +-
 sound/core/pcm.c                                |    3 +-
 sound/core/pcm_lib.c                            |   69 +-
 sound/core/pcm_native.c                         |   50 +-
 sound/virtio/virtio_card.c                      |  159 +-
 sound/virtio/virtio_card.h                      |    6 +
 sound/virtio/virtio_ctl_msg.c                   |  433 ++++-
 sound/virtio/virtio_ctl_msg.h                   |   40 +-
 sound/virtio/virtio_kctl.c                      |  109 +-
 sound/virtio/virtio_pcm.c                       |  105 +-
 sound/virtio/virtio_pcm.h                       |  194 +-
 sound/virtio/virtio_pcm_msg.c                   |  821 ++++++++-
 sound/virtio/virtio_pcm_ops.c                   | 2202 +++++++++++++++++++++--
 17 files changed, 3938 insertions(+), 351 deletions(-)
---
base-commit: 9cef9067672e1bdd71b397264d03515ffed099f7
change-id: 20261113-fix-virtio-snd-recovery-final-401a48b55378

Best regards,
--  
Joonho Lee <mynameisjune111@gmail.com>

