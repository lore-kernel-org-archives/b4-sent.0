From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH 0/2] regulator: Add Samsung S2MPB02 PMIC regulator support
Date: Sun, 20 Dec 2026 09:10:37 +0000
Message-Id: <20261220-regulator-s2mpb02-v1-0-5159300e96fa@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/y2Nyw6CMBBFf4XM2ibDWCnhVwyLPqZYIw/bYkwI/
 24Vlyc599wNEsfACbpqg8ivkMI8FahPFdibngYWwRUGQmpqIhSRh/Wh8xxFonExSKJGyRZt3aD
 xUHZLZB/ev+a1Pzit5s42f0N/I/JzLWf50MDoxMLO4xhyV6ElYxUr5Vsty+vFNU6flUbZFvKsn
 JOGSUK/7x/iSGfEwQAAAA==
X-Change-ID: 20261220-regulator-s2mpb02-104ec0c160bf
To: lgirdwood@gmail.com, robh@kernel.org, krzk+dt@kernel.org, 
 broonie@kernel.org, conor+dt@kernel.org, andre.draszik@linaro.org
Cc: devicetree@vger.kernel.org, linux-samsung-soc@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797757837; l=1196;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=UBfKqE3oXIJDHrm9xUiA5gr24fkISFeXz2mVcaLB934=;
 b=R/bFM3H2ABa6/joNovkuQh5Bg7KXk3lFSIFnYrsewGRS75/c57ACfg098N15pk+Nd8PW9WeqU
 sLawXbd/Y9QCwfmzIruMWtZ2rZE+WAVezktkG4BvESN144TyBIAWxXc
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the S2MPB02 buck and LDO supplies and preserve the boot
selection of externally controlled buck rails. BB1 and the other
functions of the companion PMIC are outside this series.

OpenAI Codex (GPT-6) assisted with a review of kernel conflicts,
matching, error paths and submission rules, then revised the code,
bindings and commit messages. Checks included git apply, checkpatch,
arm64 W=1 object builds and targeted DT schema validation. These
revisions have not been tested on hardware.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
Jiang Tianyou (2):
      regulator: dt-bindings: Describe Samsung S2MPB02 regulators
      regulator: Add support for Samsung S2MPB02

 .../bindings/regulator/samsung,s2mpb02.yaml        |  75 +++++++
 drivers/regulator/Kconfig                          |  11 +
 drivers/regulator/Makefile                         |   1 +
 drivers/regulator/s2mpb02-regulator.c              | 230 +++++++++++++++++++++
 4 files changed, 317 insertions(+)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-regulator-s2mpb02-104ec0c160bf

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

