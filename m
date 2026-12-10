From: Daniel Scheller <d.scheller@gmx.net>
Subject: [PATCH 0/6] media: dvb-frontends: mxl5xx: Improvements and vendor
 driver align
Date: Thu, 10 Dec 2026 12:23:21 +0100
Message-Id: <20261210-mxl5xx-improvements-v1-0-c4443f31b5ef@gmx.net>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/z2NQW7DIBQFr2KxLpGBGoNXvUeVBf58UtoAKRALK
 crdQ5yqy5Hem7mRgtljIctwIxk3X3yKHdjbQODLxBNSbzsTPnLJ+KhpaOepNerDJacNA8ZaqBY
 WwNpRzEaT/rxkdL7t1s/ji8t1/UaoT9XfIuPvtefqa0YClmL23DLsMcb/Y11GIyQ4J/ihG6OMI
 pvfpRPaMaE/TqEdItandzUFKaQQfF2GdTagZmYNolbMMS2Fk4JPSjqnV22VVoCTteR4vz8A92F
 ZxwkBAAA=
X-Change-ID: 20261209-mxl5xx-improvements-93dccdd037a9
To: Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Daniel Scheller <d.scheller@gmx.net>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796901815; l=3530;
 i=d.scheller@gmx.net; s=20261129; h=from:subject:message-id;
 bh=IJyHNjE07W/0OdZVhdzkJttnJ3EVKa0lgxLCGpCgG00=;
 b=sWvQUkMCPPIHJ5B7JHkWLGogkYW5zhcEW6Za5thWajQT7QWVoz8ATfT4xTC0eYHNdcT+s/Di2
 U5i+vY8gKxnDWRE8DsUf/vz7oCV9q2QhsVyvtIDFeJ+5yc00Sstav58
X-Developer-Key: i=d.scheller@gmx.net; a=ed25519;
 pk=2LcH+xQ4VWOYJQT3ZdSU/QHVsQ0fbgmqrzjNQvHryDw=
X-Endpoint-Received: by B4 Relay for d.scheller@gmx.net/20261129 with auth_id=1685
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi Mauro,
Hi linux-media,

this series brings the mxl5xx tuner-demodulator driver more closely in
line with the card vendor's out-of-tree driver maintained at [1], from
which the in-tree driver was initially sourced.

Changes in this series:

- The major change: The original register field definitions are restored,
  though only the ones that are actually used throughout the driver, to
  avoid introducing unused defines. More of the remaining definitions can
  be added later if needed. The accompanying macros (GET_/SET_REG_FIELD)
  are restored as well.

  The original definitions were initially stripped and replaced with their
  resulting values. However, at least one of these replacements was
  reported to be incorrect ([2]) and subsequently fixed by [3].

  To avoid such mistakes in the future, to make the driver more readable
  and also make it easier to sync with the original code, this replacement
  is "reverted" in the first two patches, split into separate patches for
  read and write operations. Since there are only a handful of reads,
  handling them separately first makes the changes easier to review before
  addressing the larger number of writes.

- The statistics reporting in read_ber() is incorrect. This is fixed and
  brought in line with the out-of-tree implementation.

- In the out-of-tree driver, read_snr() and read_signal_strength() 
  additionally clamp the register values to 16 bits. This behavior is
  adopted as well.

- Two additional patches address log verbosity and a typo.

This series (specifically the register field definition _write_ patch)
depends on the patch at [3]. That patch is still awaiting review and merge.
Without it, the write patch will conflict in the config_ts() function.

Note that checkpatch.pl reports multiple instances of "Macros with complex
values should be enclosed in parentheses" for the restored register field
definitions. This is intentional, as the comma-separated values are
expanded into individual function arguments by SET_REG_FIELD_DATA(). This
is explained in the corresponding commit messages as well.

Best regards,
Daniel Scheller

[1] https://github.com/DigitalDevices/dddvb/tree/master/frontends
[2] https://lore.kernel.org/linux-media/8b020d3b140ec3ac5036ee85ebf45f9796275d1e.camel@gmx.de/
[3] https://lore.kernel.org/linux-media/20261129-mxl5xx-fix-ncoclock-v1-1-e1746f39f139@gmx.net/

Signed-off-by: Daniel Scheller <d.scheller@gmx.net>
---
Daniel Scheller (6):
      media: dvb-frontends: mxl5xx: Restore register field definitions for reads
      media: dvb-frontends: mxl5xx: Restore register field definitions for writes
      media: dvb-frontends: mxl5xx: Fix BER reporting
      media: dvb-frontends: mxl5xx: Improve SNR and signal strength reporting
      media: dvb-frontends: mxl5xx: Report FW state only on FW failure
      media: dvb-frontends: mxl5xx: Fix so_cid typo in validate_sku()

 drivers/media/dvb-frontends/mxl5xx.c      | 561 ++++++++++++------------------
 drivers/media/dvb-frontends/mxl5xx_defs.h |   3 +
 drivers/media/dvb-frontends/mxl5xx_regs.h | 171 ++++++++-
 3 files changed, 391 insertions(+), 344 deletions(-)
---
base-commit: b7ac871daee981f1963f632586ff9b9d898ce5dd
change-id: 20261209-mxl5xx-improvements-93dccdd037a9
prerequisite-message-id: 20261129-mxl5xx-fix-ncoclock-v1-1-e1746f39f139@gmx.net
prerequisite-patch-id: 719df6eac40e02a8b8b0cb4bcdc8ad6069045d9b

Best regards,
--  
Daniel Scheller <d.scheller@gmx.net>

