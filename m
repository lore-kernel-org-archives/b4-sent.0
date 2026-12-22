From: Mayank Raut <msingh2127@gmail.com>
Subject: [PATCH 0/2] Bluetooth: btrtl: Add RTL8822ES (UART) support
Date: Tue, 22 Dec 2026 09:29:42 +0000
Message-Id: <20261222-rtl8822es-bt-v1-0-106cae069e73@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAZDKmsC/yWNwQrCMBBEf6Xs2YVkLVr9FfGQ3aw2IlGyUQql/
 25jj2+YeTODaUlqcO5mKPpNll55Bb/rQMaQ74oprgzk6OCJCEt9DgORGnJFF6Oc1O+dcA/r5F3
 0lqa/7nLd2D78UKnN0RocTJFLyDK2yISQe8w6Vdwu/BGW5QeTSl7TlwAAAA==
X-Change-ID: 20261222-rtl8822es-bt-0ddc9e130cb4
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Vasily Khoruzhick <anarsoul@gmail.com>, 
 Alistair Francis <alistair@alistair23.me>, Max Chou <max.chou@realtek.com>, 
 Hilda Wu <hildawu@realtek.com>, linux-bluetooth@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797931788; l=1946;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=qb7HkkuCB2Ko07ngqHUL2Fl2BFzLC5Lnywje5Xy6oaM=;
 b=8+T3kTDk+Mbu8bnbjG4yAVTzC+eJ+8O1CJmrjlsgT9QjuK6UAXYIE6P/GRlMA5YDSY2cWIkOR
 ZKP9A/o1PpfAPHoj2TJfJo3GMbaIBt9acG3LE3p3+DfSVAK4c+EQ1dT
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Realtek RTL8822ES combines an SDIO Wi-Fi function with a Bluetooth
function on a UART, like the RTL8822CS. On the UART bus btrtl detects
it but has no IC table entry for it, so setup sends the drop firmware
command, resets the controller and loops.

Patch 1 documents realtek,rtl8822es-bt with realtek,rtl8822cs-bt as the
fallback, as for the RTL8852BS. hci_h5 already matches the fallback.
Patch 2 adds the UART entry, project ID 33 and wideband speech.

The firmware is not in linux-firmware yet. The driver expects
rtl_bt/rtl8822es_fw.bin and rtl_bt/rtl8822es_config.bin. For testing
I used the files from the board's Android vendor partition, which
report project ID 33 and firmware version 0x311fe5e7.

Max, Hilda: could Realtek submit the RTL8822ES UART firmware to
linux-firmware, or let me know if these files should not be used with
this entry?

Testing: Booted next-20261217 with the SC2 series and these patches on
a Jio JMSC200A (Amlogic S905X4) with the RTL8822ES on UART E, using
hci_uart with H5 and Realtek support. btrtl loaded the firmware and
configuration, the controller powered up and a 30 s scan found 8
devices. No HCI command timeouts. The board device tree change that
enables UART E will be part of the SC2 device tree series.

Tool use: Claude (Anthropic) and GPT (OpenAI) assisted with porting,
review, builds, hardware tests and drafting the submission.

---
Mayank Raut (2):
      dt-bindings: net: bluetooth: realtek: Add RTL8822ES
      Bluetooth: btrtl: Add support for RTL8822E with UART interface

 .../bindings/net/bluetooth/realtek,bluetooth.yaml          |  9 ++++++---
 drivers/bluetooth/btrtl.c                                  | 14 ++++++++++++++
 2 files changed, 20 insertions(+), 3 deletions(-)
---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261222-rtl8822es-bt-0ddc9e130cb4

Best regards,
--  
Mayank Raut <msingh2127@gmail.com>

