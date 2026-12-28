From: Christopher Griffin <christophergriffin05@gmail.com>
Subject: [PATCH 0/3] mtd: parsers: qcom: Accept partition tables with up to
 80 entries
Date: Mon, 28 Dec 2026 09:47:28 -0600
Message-Id: <20261228-mtd-qcomsmem-80-v1-0-2c7aaee8ff16@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAJCEMmsC/yXMTQqDMBBA4avIrB1IBq3Sq4gLTcZ2CvEnoyKId
 29ql9/ivROUo7DCMzsh8i4q05hg8wzcuxtfjOKTgQw9LFGNYfW4uClo4IC1wZIqKv1ge1MVkKo
 58iDHfWzav3XrP+zW3wau6wsP3kvjcwAAAA==
X-Change-ID: 20261228-mtd-qcomsmem-80-52725df1b074
To: Miquel Raynal <miquel.raynal@bootlin.com>, 
 Richard Weinberger <richard@nod.at>, Vignesh Raghavendra <vigneshr@ti.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Manivannan Sadhasivam <mani@kernel.org>, linux-mtd@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798472848; l=1428;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=qruqK7JBBlp3+ff7vENxRtRCxW1Yfs70oMdNEYCi5WA=;
 b=bL3mgtssgOJYqUfUPc2PpOD8uyHhWt6euj0EFlyzsRHGfkfB4gSpIOTE3n42W/Tu3p9CI5H7t
 zobKQ0NStuRBwbI4Lsa2Zj0zuo708FXxjhtoa67j9wahDLBe4vJqMfB
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Inseego FX4200, a 5G router with a Qualcomm SDX72, has 56 partitions
in the version 4 table that the boot loader leaves in SMEM. The parser
stops at 48.

Patch 1 fixes a missing length check that is there without the new
limit. Patches 2 and 3 raise the limit to that of the vendor's driver.

This version is only compile tested. What ran is a backport of patches 1
and 3 to 6.18.68, with the same code changes, on one FX4200, started from
RAM. The parser found all 56 partitions. Two of them, and the first 16 MB
of a third, had the same checksums as under the vendor's system. Nothing
was written to the flash.

Not tested: a table that is too short, which patch 1 refuses, and version
3 tables.

This work was written with Claude, an AI coding assistant, from the
analysis to the text.

---
Christopher Griffin (3):
      mtd: parsers: qcom: Check the length of the partition table
      dt-bindings: mtd: partitions: qcom,smem-part: V4 tables hold 80 entries
      mtd: parsers: qcom: Accept up to 80 partitions

 .../bindings/mtd/partitions/qcom,smem-part.yaml    |  2 +-
 drivers/mtd/parsers/qcomsmempart.c                 | 34 +++++++++-------------
 2 files changed, 14 insertions(+), 22 deletions(-)
---
base-commit: d9b68b04256078f8918d9f6bfeabcc85f98aa83c
change-id: 20261228-mtd-qcomsmem-80-52725df1b074

Best regards,
--  
Christopher Griffin <christophergriffin05@gmail.com>

