From: Bin Luo <luob87709@gmail.com>
To: bleung@chromium.org, tzungbi@kernel.org, abhishekpandit@chromium.org
Cc: jthies@google.com, akuchynski@chromium.org, groeck@chromium.org, 
 chrome-platform@lists.linux.dev, linux-kernel@vger.kernel.org
Subject: [PATCH 0/3] platform/chrome: cros_ec_typec: fix altmode work UAFs
 and ABBA deadlock
Date: Mon, 07 Dec 2026 18:54:39 +0800
Message-ID: <20261207105439.380-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796640879; l=1749;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=WoDiyZzMgR1go+sTZjJtn8z34W2C/i8mTllsp4CMnqk=;
 b=8XzsSRIxLPgFMG8S3vt+OpJ20yI/4T75Mytu9sMtQsa3IL4f63yQZ7SBZVm69UsGWHW4IjjRs
 XUb1YIP+jc/Ad36jVgOsPhX6FWpb59ezwsqg1sqEADiZPWZKt/rFIkR
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes three related concurrency and lifetime bugs in the
ChromeOS EC Type-C altmode implementation (cros_typec_altmode.c and
cros_ec_typec.c), all reproduced and verified in QEMU KVM with KASAN,
PROVE_LOCKING, and DEBUG_OBJECTS_WORK on v7.4-rc4:

1. Drop &adata->lock before calling typec_altmode_vdm() in
   cros_typec_altmode_work() to eliminate an ABBA circular locking
   deadlock between &adata->lock and &dp->lock.
2. Register a devm action calling disable_work_sync(&adata->work) so
   adata->work is synchronized and disabled before altmode release
   frees adata and alt (fixing a slab-use-after-free reproduced with
   both DEBUG_OBJECTS_WORK and KASAN).
3. Disable and re-enable the paired port altmode's adata->work around
   partner altmode unregistration in cros_typec_unregister_altmodes()
   (fixing a slab-use-after-free in dp_altmode_vdm() during partner
   hot-unplug / removal).

All three patches have been verified together with W=1 builds (0 warnings),
checkpatch.pl --strict (0 errors, 0 warnings), and a KUnit lifecycle
suite covering DisplayPort, Thunderbolt, and real typec_displayport
partner-then-port hot-unplug cycles (90 cycles total; 0 KASAN, 0 ODEBUG,
0 LOCKDEP, 0 WARN).

Bin Luo (3):
  platform/chrome: cros_typec_altmode: drop lock before
    typec_altmode_vdm()
  platform/chrome: cros_typec_altmode: disable work on altmode release
  platform/chrome: cros_ec_typec: disable altmode work during partner
    removal

 drivers/platform/chrome/cros_ec_typec.c      |  9 +++
 drivers/platform/chrome/cros_typec_altmode.c | 77 ++++++++++++++++++--
 drivers/platform/chrome/cros_typec_altmode.h | 15 ++++
 3 files changed, 95 insertions(+), 6 deletions(-)

-- 
2.43.0


