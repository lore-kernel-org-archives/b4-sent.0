From: Raffaele Tranfaglia <raffaele.tranfaglia@gmail.com>
Subject: [PATCH v4 0/3] regmap: handle values wider than val_bits
 consistently
Date: Sun, 06 Dec 2026 12:28:06 +0000
Message-Id: <20261206-regmap-kunit-val-bits-v4-0-b8b9bac69d9a@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4XNS47CMBAE0Ksgr6eRux1izIp7IBbxB2iGJMgO1
 oxQ7o4DmwgJsSyp6tVdpBA5JLFZ3EUMmRP3XQnVz0K4U9MdA7AvWZCkGhE1xHBsmyv83joeIDc
 XsDwkqCutlFwFuVZWlO01hgP/Pd3d/pXTzZ6DGyZsapw4DX38fx5nnHrfPjICQoPOS5K1ItTb0
 uLL0vWtmD4yzRRafVIIJKzRW2W1cV4d3hU1V8wnRRWlMsagJkIvq7kyjuMDiMV48lgBAAA=
X-Change-ID: 20261117-regmap-kunit-val-bits-6473305e083b
To: Mark Brown <broonie@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Danilo Krummrich <dakr@kernel.org>, 
 Johan Hovold <johan@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: Andy Shevchenko <andriy.shevchenko@intel.com>, 
 Jonathan Cameron <jic23@kernel.org>, linux-iio@vger.kernel.org, 
 linux-kernel@vger.kernel.org, driver-core@lists.linux.dev, 
 linux-sound@vger.kernel.org, Neo Chang <YLCHANG2@nuvoton.com>, 
 Raffaele Tranfaglia <raffaele.tranfaglia@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796560089; l=2548;
 i=raffaele.tranfaglia@gmail.com; s=20261011; h=from:subject:message-id;
 bh=ebgJ/VOMEQFYsbpq2vPn51loSbpohN/4yNi4fvhBH7k=;
 b=TC3F7yKZE76gx+Z7dN8WQlW1SrfO8slaprIe9lTFgE9aNEU3hEzcT92jVdkpNpIr9Q3cqnEOx
 sdEd0b5flylBdAvMV4mbofQxr70MC6PldyRh6hY50gKruh4JXYrtKI0
X-Developer-Key: i=raffaele.tranfaglia@gmail.com; a=ed25519;
 pk=mweuSGNM6vguCTdqa+aiHwMXdgk70suj2wolzCp6XGM=
X-Endpoint-Received: by B4 Relay for raffaele.tranfaglia@gmail.com/20261011 with auth_id=1160
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

regmap_write() takes an unsigned int, and what happens to the bits above
val_bits currently depends on the bus and on the cache type. As agreed
on the RFC, mask them in the core, before the cache is updated.

Patch 1 prepares nau8360, which sets val_bits = 16 but writes 32-bit
values to its DSP registers, so it would break with the masking.
Patch 2 adds the masking.
Patch 3 adds the KUnit tests from the RFC, which now pass.

I searched for other drivers whose reg_write() handles more bits than
val_bits and found no other clear case, but the search cannot be
exhaustive. Implementations of reg_update_bits() do not go through
_regmap_write() and are not changed.

The regmap KUnit tests pass on arm64 QEMU. The nau8360 change is only
compile tested.

I prepared these patches with the help of an AI coding assistant, and
reviewed and tested them myself.

---
Changes in v4:
- Mask the value in _regmap_multi_reg_write() in a separate statement,
  after a blank line, and reword the regmap_write() kernel-doc (Andy).
- Rebased on the current regmap for-7.5.
- Link to v3: https://patch.msgid.link/20261129-regmap-kunit-val-bits-v3-0-499917221d04@gmail.com

Changes in v3:
- Simplify the val_mask computation, no regmap uses val_bits above 32
  (Andy).
- Rebased on the current regmap for-7.5.
- Collect Reviewed-by for patch 3 (Andy).
- Link to v2: https://patch.msgid.link/20261125-regmap-kunit-val-bits-v2-0-81db3b79cd3f@gmail.com

Changes in v2:
- No longer an RFC.
- New patch masking the values in the regmap core (Andy, Mark).
- New patch preparing nau8360.
- Use be16_to_cpup()/le16_to_cpup() instead of casts in the tests (Andy,
  Mark).
- Rebased on regmap for-7.5.
- Link to v1: https://patch.msgid.link/20261117-regmap-kunit-val-bits-v1-1-a1cd02063217@gmail.com

---
Raffaele Tranfaglia (3):
      ASoC: codecs: nau8360: set val_bits to the widest register size
      regmap: mask values to val_bits on write
      regmap: kunit: add tests for values wider than val_bits

 drivers/base/regmap/internal.h     |  1 +
 drivers/base/regmap/regmap-kunit.c | 60 ++++++++++++++++++++++++++++++++++++++
 drivers/base/regmap/regmap.c       | 15 ++++++++++
 sound/soc/codecs/nau8360.c         |  3 +-
 sound/soc/codecs/nau8360.h         |  3 +-
 5 files changed, 79 insertions(+), 3 deletions(-)
---
base-commit: e882421357bdd7c951f1cbdbaed4397b74219f7e
change-id: 20261117-regmap-kunit-val-bits-6473305e083b

Best regards,
--  
Raffaele Tranfaglia <raffaele.tranfaglia@gmail.com>

