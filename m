From: Han Gao <gaohan@iscas.ac.cn>
Subject: [PATCH 0/4] riscv: dts: thead: th1520: describe the CLINT as
 ACLINT devices
Date: Mon, 07 Dec 2026 00:44:19 +0800
Message-Id: <20261207-th1520-aclint-v1-0-44c738580a61@iscas.ac.cn>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/y2NSwqEMBAFryK9nkDS/nCuMrjQ2GqLZDSJIoh3N
 36WBfXq7eDIMjn4RjtYWtnx3wRQnwh0X5mOBDeBASVmCmUufK9SlKLSIxsvsqZIUCPJNI8hbCZ
 LLW9371c+7JZ6IO2vyGtYmpdw5F/tOE4cluj7hgAAAA==
X-Change-ID: 20261207-th1520-aclint-6d942c2e0573
To: Thomas Gleixner <tglx@kernel.org>, Radu Rendec <radu@rendec.net>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Inochi Amaoto <inochiama@outlook.com>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, 
 Drew Fustini <fustini@kernel.org>, Guo Ren <guoren@kernel.org>, 
 Fu Wei <wefu@redhat.com>, Paul Walmsley <pjw@kernel.org>, 
 Palmer Dabbelt <palmer@dabbelt.com>, Albert Ou <aou@eecs.berkeley.edu>, 
 Alexandre Ghiti <alex@ghiti.fr>
Cc: Han Gao <rabenda.cn@gmail.com>, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-riscv@lists.infradead.org, 
 Han Gao <gaohan@iscas.ac.cn>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796575473; l=1341;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=mDNDAhBpPB6krtZbqRXOOnxIypauo6FighBhCvJmlNA=;
 b=ZA98LF4b5k87VCwGUWGu7LhUWnOWE1d03s3goI08EMzx1fDC0jQ3UCNBdECu8vJOP7C9ciNJ9
 KdHjMbGor0MCfrEdTuwexmR6d/ceFfvh/I0CV/27BiMOktXT31M0QUg
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The TH1520 CLINT uses the T-HEAD C900 ACLINT layout. Patches 1 to 3 add
TH1520 compatibles to the MSWI, SSWI and MTIMER bindings. Patch 4
describes the CLINT with these nodes. Linux then sends IPIs through the
SSWI instead of the SBI.

The SSWI needs firmware to set MXSTATUS.CLINTEE. Guo Ren's series drops
the CLINTEE check from the SSWI driver and adds a C900 SSWI compatible:
https://lore.kernel.org/all/20261129-sswi-v1-1-003d9b8b9588@kernel.org/

On a Milk-V Meles, the kernel uses the SSWI for IPIs on all four CPUs.

---
Han Gao (4):
      dt-bindings: interrupt-controller: thead,c900-aclint-mswi: Add T-HEAD TH1520
      dt-bindings: interrupt-controller: thead,c900-aclint-sswi: Add T-HEAD TH1520
      dt-bindings: timer: thead,c900-aclint-mtimer: Add T-HEAD TH1520
      riscv: dts: thead: th1520: describe the CLINT as ACLINT devices

 .../thead,c900-aclint-mswi.yaml                    |  1 +
 .../thead,c900-aclint-sswi.yaml                    |  1 +
 .../bindings/timer/thead,c900-aclint-mtimer.yaml   |  1 +
 arch/riscv/boot/dts/thead/th1520.dtsi              | 29 ++++++++++++++++------
 4 files changed, 25 insertions(+), 7 deletions(-)
---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261207-th1520-aclint-6d942c2e0573

Best regards,
--  
Han Gao <gaohan@iscas.ac.cn>

