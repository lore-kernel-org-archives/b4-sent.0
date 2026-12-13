From: Han Gao <gaohan@iscas.ac.cn>
Subject: [PATCH 0/2] PCI: sg2042: Disable the Completion Timeout on Sophgo
 SG2042 Root Ports
Date: Mon, 14 Dec 2026 04:06:18 +0800
Message-Id: <20261214-b4-sg2042-pcie-cto-v1-0-2135fb251015@iscas.ac.cn>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIALr6HmsC/x3MPQqAMAxA4atIZgNtrD/1KuKgNWoWlVZEKL27x
 fEb3osQ2AsH6IsInh8Jch4ZuizA7dOxMcqSDaSo0aQNzgbDRsoQXk4Y3X1ia5euUk1trO0gh5f
 nVd5/OowpfalQvOdkAAAA
X-Change-ID: 20261214-b4-sg2042-pcie-cto-79d830654998
To: Aksh Garg <a-garg7@ti.com>, Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, Rob Herring <robh@kernel.org>, 
 Bjorn Helgaas <bhelgaas@google.com>, Chen Wang <unicorn_wang@outlook.com>
Cc: Chen Wang <chen.wang@linux.dev>, Inochi Amaoto <inochiama@gmail.com>, 
 Han Gao <rabenda.cn@gmail.com>, linux-pci@vger.kernel.org, 
 sophgo@lists.linux.dev, stable@vger.kernel.org, 
 Han Gao <gaohan@iscas.ac.cn>, Jingkun Zheng <zhengjingkun@iscas.ac.cn>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797192389; l=966;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=WeeklDyTcvzwER2fEsa3jAYrtwSKZNV8LrNaNjk0t+w=;
 b=6EuVGFR6LPNUFBoE9xLAHFGpL/1Jhv3i/3ihHIRY4H+7iaGoj9hdpApwkgWEi4LL9pQGF9elG
 KbKnpKTEOB7BXkSABEKDJ+inYKZIVc0mJcaJWlIofcxzjwymkB8r5mr
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On Milk-V Pioneer v1.3 with an AMD Radeon RX 6400, the SG2042 Root Port
records Completion Timeout and Unexpected Completion errors during every
amdgpu PSP memory training, and some boots hang. Patch 2 has the details.

Patch 1 adds a Cadence host flag to disable the Completion Timeout on
the Root Port. Patch 2 sets it for SG2042.

Tested on Milk-V Pioneer v1.3 with an AMD Radeon RX 6400.

---
Han Gao (2):
      PCI: cadence: Add flag to disable the Completion Timeout on Root Ports
      PCI: sg2042: Disable the Completion Timeout on Sophgo SG2042 Root Ports

 drivers/pci/controller/cadence/pcie-cadence-host.c | 8 ++++++++
 drivers/pci/controller/cadence/pcie-cadence.h      | 2 ++
 drivers/pci/controller/cadence/pcie-sg2042.c       | 1 +
 3 files changed, 11 insertions(+)
---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261214-b4-sg2042-pcie-cto-79d830654998

Best regards,
-- 
Han Gao <gaohan@iscas.ac.cn>

