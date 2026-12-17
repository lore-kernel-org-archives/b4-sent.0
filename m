From: Eric Yun Lin Chiang <ericyunlinchiang@gmail.com>
Subject: [PATCH v2 0/3] mtd: spi-nor: fix die handling for unexpected SFDP
 die layouts
Date: Thu, 17 Dec 2026 18:40:32 +0800
Message-Id: <20261217-b4-spinor-dice-v2-v2-0-c3c9f1ade589@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIACC8I2sC/x3MQQqAIBBA0avIrBvIodK6SrSonGo2KgoRSHdPW
 r7F/wUyJ+EMkyqQ+JYswVdQo2C/Vn8yiqsGamnQpA1uHeYoPiR0sjPehMPozOZsb401ULuY+JD
 nf87L+360EkxfYwAAAA==
To: pratyush@kernel.org, mwalle@kernel.org
Cc: miquel.raynal@bootlin.com, tudor.ambarus@linaro.org, 
 linux-kernel@vger.kernel.org, richard@nod.at, vigneshr@ti.com, 
 linux-mtd@lists.infradead.org, takahiro.kuwano@infineon.com, 
 Eric Yun Lin Chiang <ericyunlinchiang@gmail.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797504050; l=4630;
 i=ericyunlinchiang@gmail.com; s=buildserver; h=from:subject:message-id;
 bh=PFM3/xAz465SRTL///9D1xQe2DfIoALbXnUJS0lSpzs=;
 b=Nv8LeK5QbbPaFoJuCVRmJb9z0xKAMdGIRB8izAeRTJk7uhXOQT3sfrRaIAVm2xMZS8sUwz2ol
 Y05NB4SgYcAAWUiYM5mNy9YGzcGyrJjUWkE78Z5r0OviYMZBgdSQVkl
X-Developer-Key: i=ericyunlinchiang@gmail.com; a=ed25519;
 pk=SLmxL70hUNjRfGszN4A3xVdFdXkbmwKTu3X58JWsH2I=
X-Endpoint-Received: by B4 Relay for ericyunlinchiang@gmail.com/buildserver with auth_id=1832
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These fix three ways a die layout taken from SFDP can make SPI NOR use
memory it never wrote or erase more than asked:

1. spansion: the 2 Gb override raised n_dice to 2 even when SFDP gave a
   single die, so the per-die loops read a vreg_offset entry that was
   never written.
2. sfdp: an SCCR multi-chip map without a usable SCCR map leaves
   vreg_offset[0] unwritten, and a multi-chip map listed before the SCCR
   map lost its offsets.
3. core: die erase assumes equal, power-of-two dice. With three dice, a
   64 KiB erase at offset 0 erased the whole first die and kept going
   past the end of the flash; with a 96 MiB density and one die, a
   32 MiB erase issued 43 whole-chip erases on 32-bit and returned 0.

Changes in v2:
- Patch 1 (Takahiro): the 2 Gb parts are dual-die, so the s25hx_t fixup
  now adds die 1 with the offset from the public datasheet (002-12340
  Rev *S, Chinese edition, table 87, p.206) when SFDP describes one die
  at the datasheet's die 0 offset; otherwise, and for s28hx_t (no public
  value), it keeps one die and warns. Subject changed.
- Patch 2: the multi-chip map is now parsed after the other parameter
  tables, so the result does not depend on the header order. Subject
  changed.
- Cc: stable dropped from all three patches: no affected part is known.
- Each commit names the AI tool and what it did in one line.
- Patch 3 (sashiko-bot): the die alignment check stays inside
  if (n_dice), as before the series. v1 moved it out, so with no die
  maps a 4 GiB erase whose u32 length truncates to 0 took the die path.
  The older u32 truncation itself is left for a separate patch.

v1: https://lore.kernel.org/r/20261211003619.178630-1-ericyunlinchiang@gmail.com

All three need an SFDP table that does not describe the part as the
datasheet does. I do not know of a real part with such a table and have
no multi-die part, so this is not tested on hardware.

Testing: KUnit tests, not included here, that call the real
spi_nor_parse_sfdp(), spi_nor_scan() and mtd->_erase() behind a fake
spi-mem controller serving synthetic SFDP images, and log every erase
and read-any-register command. Run under QEMU (kunit.py, clang 21) on
x86_64 and ARM32 with KASAN, and on x86_64 with KMSAN:
- patch 1: 2 Gb s25hx_t and s28hx_t IDs; SFDP with 2 or 4 dice gives two
  dice and die 1 registers at the SFDP offset; one die gives two dice
  with die 1 at 08800000h for s25hx_t, and one die with a warning for
  s28hx_t or for a die 0 offset other than 00800000h. Before the series,
  the one-die cases read die 1 at an unwritten offset: KMSAN reports it,
  KASAN does not (devres rounds the allocation up to the kmalloc bucket).
- patch 2: the multi-chip map with no SCCR map is dropped; listed before
  or after the SCCR map, it gives the same two dice and die 1 offset.
- patch 3: the erase command sequences in the list above before; after,
  16 or 8192 4 KiB sector erases for the partial requests and one chip
  erase for a whole single-die flash. Two-die whole-chip and die-sized
  erases keep the die path.
With 42 public SFDP dumps from the list archive (sha256 checked against
the posted value; 9 with an SCCR map, 1 of them with a multi-chip map),
the series changes neither the parsed parameters nor the erase command
sequences (1172 erases), on x86_64 and ARM32.
drivers/mtd/spi-nor/ builds with W=1 after each commit on x86_64 (clang),
ARM32 and arm64 (gcc) with no warnings. I can send the tests if they
are wanted.

Not done: the volatile quad enable and octal DTR loops write registers
at the per-die offsets; that is from reading the code, not run. Flash
larger than 4 GiB is not covered.

All three patches were found, fixed and tested with an AI coding
assistant (Claude): it found the problems while reviewing the SPI NOR
code and drafted the fixes and the tests. I reviewed them and am
submitting them; each commit says so in one line.

---
Eric Yun Lin Chiang (3):
      mtd: spi-nor: spansion: fix the die count of 2 Gb parts
      mtd: spi-nor: sfdp: parse the SCCR multi-chip map after the SCCR map
      mtd: spi-nor: erase by die only when the dice split the flash evenly

 drivers/mtd/spi-nor/core.c     | 19 +++++++---
 drivers/mtd/spi-nor/sfdp.c     | 21 ++++++++++-
 drivers/mtd/spi-nor/spansion.c | 83 +++++++++++++++++++++++++++++++++++++++---
 3 files changed, 110 insertions(+), 13 deletions(-)
---
base-commit: 7a7f426ca93dbbcb0a2b4f52fe48226fc2be71ca
change-id: 20261217-b4-spinor-dice-v2-69d7bd858787

Best regards,
-- 
Eric Yun Lin Chiang <ericyunlinchiang@gmail.com>

