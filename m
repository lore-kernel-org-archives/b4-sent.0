From: Weidong Wang <weidongw@illinois.edu>
Subject: [PATCH 0/2] fbdev: au1100fb, au1200fb: Fix off-by-one in setcolreg
 palette check
Date: Wed, 23 Dec 2026 12:15:09 -0600
Message-Id: <20261223-kbug-l3937-v1-0-2e213ff2821f@illinois.edu>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAK4PLGsC/yXMQQ5AMBBA0avIrDWpVihXEQvVwSBIqyIRd1cs3
 +L/CxxaQgdldIHFgxytS0ASR9AOzdIjIxMMgossEUKySfuezbKQOdOdMjLlSnGjIASbxY7Ob1b
 Vv53XI7b7e4D7fgCIKMBCbgAAAA==
X-Change-ID: 20261223-kbug-l3937-bf8d340880d8
To: Helge Deller <deller@gmx.de>
Cc: linux-fbdev@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798049712; l=1024;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=cePz61PUM+ZQjDlPpSdkwResiTaNJoOdqSDnodyXFpI=;
 b=NkQDXRFql3aj3IqoM/bl4rQsPOWe27Kl/sa88CJfj6jGwbaurMM/QoM2jWsmnqyi+e3tbRU6c
 XXPIVto1/MZCtT3kaaIIuA4fNPiLfKEw8C93jjvlFJXsrVrPZ0IS88N
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

au1100fb and au1200fb share the same truecolor setcolreg code: the
pseudo palette has 16 entries, but color register 16 is accepted and
written one entry past its end. One patch per driver.

The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Cross-compiled for MIPS (db1xxx_defconfig, W=1):
  drivers/video/fbdev/au1100fb.o drivers/video/fbdev/au1200fb.o; no
  new warnings.
- Not tested on hardware.
- checkpatch.pl --strict: no errors or warnings.

---
Weidong Wang (2):
      fbdev: au1100fb: Fix off-by-one in setcolreg palette check
      fbdev: au1200fb: Fix off-by-one in setcolreg palette check

 drivers/video/fbdev/au1100fb.c | 2 +-
 drivers/video/fbdev/au1200fb.c | 2 +-
 2 files changed, 2 insertions(+), 2 deletions(-)
---
base-commit: 69975cbda1533d0f89e9cfae56fa35e96fcf85e5
change-id: 20261223-kbug-l3937-bf8d340880d8

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

