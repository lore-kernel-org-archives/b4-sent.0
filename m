From: Eric Yun Lin Chiang <ericyunlinchiang@gmail.com>
Subject: [PATCH v3 0/2] mtd: spi-nor: fix die handling for unexpected SFDP
 die layouts
Date: Fri, 18 Dec 2026 18:10:24 +0800
Message-Id: <20261218-b4-spinor-dice-v3-v3-0-4d2893a62235@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAJAGJWsC/x3MTQqAIBBA4avIrBvwpyK6SrQwHWs2KgoSRHdPW
 n6L9x6oVJgqrOKBQo0rp9hhBgHusvEkZN8NWupZabXgMWLNHFNBz46wGXSTX5S2cgzeQO9yocD
 3/9z29/0Apb/fU2MAAAA=
To: pratyush@kernel.org, mwalle@kernel.org
Cc: richard@nod.at, linux-mtd@lists.infradead.org, 
 linux-kernel@vger.kernel.org, miquel.raynal@bootlin.com, vigneshr@ti.com, 
 tudor.ambarus@linaro.org, Takahiro.Kuwano@infineon.com, 
 Eric Yun Lin Chiang <ericyunlinchiang@gmail.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797588639; l=4387;
 i=ericyunlinchiang@gmail.com; s=buildserver; h=from:subject:message-id;
 bh=gib4h6Ptz6wMCCQVhUQ6PjbEIpKttIKt0rkMKPmgtIE=;
 b=jhgxRnXoBjQfYzePiJiwbrPyWOObhgwWK2PszlrIliCKv+VfS10KgrvFD/1p0IrnUTqR84a/0
 QmBhmZrIAV2DbUGobyY99kvGbrpfu5X709++TORYfalTd9lNulBHZnn
X-Developer-Key: i=ericyunlinchiang@gmail.com; a=ed25519;
 pk=SLmxL70hUNjRfGszN4A3xVdFdXkbmwKTu3X58JWsH2I=
X-Endpoint-Received: by B4 Relay for ericyunlinchiang@gmail.com/buildserver with auth_id=1832
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These fix two cases where a die layout taken from SFDP is handled
wrongly:

1. sfdp: a multi-chip map listed before the SCCR map lost the offsets of
   the other dice.
2. core: die erase assumes equal, power-of-two dice. With three dice, a
   64 KiB erase at offset 0 erased the whole first die and kept going
   past the end of the flash; with a 96 MiB density and one die, a
   32 MiB erase issued 43 whole-chip erases on 32-bit and returned 0.

Changes in v3:
- v2 1/3 (spansion: 2 Gb die count) is dropped. Takahiro said they have
  no 2 Gb parts whose SFDP describes a single die, so the case it
  handled does not occur on their parts.
- Patch 1 (was 2/3): Takahiro's change replaces the v2 reordering:
  n_dice is set to 1 only when the SCCR map allocates vreg_offset. The
  v2 -EINVAL for a multi-chip map without an SCCR map is dropped:
  Takahiro said all the Spansion parts that rely on vreg_offset have a
  usable SCCR map. Subject changed.
- Patch 2 (was 3/3): Takahiro asked for the geometry check after SFDP
  parsing; it moved to spi_nor_late_init_params(), after all fixups,
  and sets SNOR_F_NO_DIE_ERASE. When the size divides evenly but not
  into power-of-two dice, a whole-chip erase now uses sector erase too
  (24576 4 KiB sector erases on the 96 MiB single-die table,
  instead of one chip erase).
- Rebased on spi-nor/next ded8be76c0fa.

v2: https://lore.kernel.org/r/20261217-b4-spinor-dice-v2-v2-0-c3c9f1ade589@gmail.com

Both need an SFDP table that does not describe the part as the
datasheet does. I do not know of a real part with such a table and have
no multi-die part, so this is not tested on hardware.

Testing: KUnit tests, not included here, that call the real
spi_nor_parse_sfdp(), spi_nor_scan() and mtd->_erase() behind a fake
spi-mem controller serving synthetic SFDP images, and log every erase
and read-any-register command. Run under QEMU (kunit.py) on x86_64 and
ARM32 with unwritten slab bytes poisoned, and the patch 1 tests also on
x86_64 with KMSAN:
- patch 1: S25 and S28 1 Gb tables with the multi-chip map listed before
  the SCCR map: before, die 1 was lost; after, both dice keep their
  SFDP offsets, as they do with the SCCR map first.
- patch 2: before, the erase command sequences in the list above;
  after, 16 or 8192 4 KiB sector erases for the partial requests,
  32768 for a whole three-die flash and 24576 for a whole 96 MiB
  single-die flash, none past the end. Two-die whole-chip and die-sized
  erases keep the die path.
- Left as is, and unchanged by the series: a multi-chip map without a
  usable SCCR map, and the case v2 1/3 handled (2 Gb table with the SCCR
  map only). Both still read an unwritten vreg_offset entry under
  KMSAN.
With 60 public SFDP dumps from the list archive (sha256 checked
against the posted value), 59 of them scanned (one has no JEDEC
ID), the series changes neither the parsed parameters nor the erase
command sequences (1698 erase requests), on x86_64 and ARM32.
drivers/mtd/spi-nor/ builds with W=1 after each commit on x86_64
(clang), ARM32 and arm64 (gcc) with no new warnings. I can send the
tests if they are wanted.

Not done: the volatile quad enable and octal DTR loops write registers
at the per-die offsets; that is from reading the code, not run.

Not fixed here: on 64-bit, a 4 GiB erase on an 8 GiB two-die table
still runs past the end, as before this series (the u32 length
truncation); that needs a separate patch.

Both problems were found and tested with an AI coding assistant
(Claude), which also drafted patch 2 and the tests; the fix in patch 1
(setting n_dice only when vreg_offset is allocated) was suggested by
Takahiro. I reviewed them and am submitting them; each commit says so.

---
Eric Yun Lin Chiang (2):
      mtd: spi-nor: sfdp: keep the multi-chip dice when the SCCR map comes later
      mtd: spi-nor: erase by die only when the dice split the flash evenly

 drivers/mtd/spi-nor/core.c    | 21 +++++++++++++++++++--
 drivers/mtd/spi-nor/core.h    |  1 +
 drivers/mtd/spi-nor/debugfs.c |  1 +
 drivers/mtd/spi-nor/sfdp.c    |  2 +-
 4 files changed, 22 insertions(+), 3 deletions(-)
---
base-commit: ded8be76c0fa9ec26ffa03e8da27c0f60f0c8c1a
change-id: 20261218-b4-spinor-dice-v3-c5d812a04fd3

Best regards,
-- 
Eric Yun Lin Chiang <ericyunlinchiang@gmail.com>

