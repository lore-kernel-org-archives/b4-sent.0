From: Fabricio Akio <fabricioakio@gmail.com>
Subject: [PATCH 0/2] SDM630: Add the SLIMbus controller
Date: Thu, 03 Dec 2026 23:01:10 -0300
Message-Id: <20261203-sdm630-slimbus-v1-0-deea19192b3e@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQqDMBBA4avIrA1MIgTrVcSFSabtFH9KxogQv
 LupXX6L9zIIRSaBrsoQaWfhdSnQdQX+PS4vUhyKwaCx2mCjJMy2QSUTzy6Jcq1/2BY1Ijko0Tf
 Sk4972A9/S3If8tvvAud5AZd0EFZyAAAA
X-Change-ID: 20261203-sdm630-slimbus-b8c9680100eb
To: Srinivas Kandagatla <srini@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: Dmitry Baryshkov <lumag@kernel.org>, 
 Martin Botka <martin.botka@somainline.org>, 
 Alexey Minnekhanov <alexeymin@minlexx.ru>, 
 Krzysztof Kozlowski <krzk@kernel.org>, linux-arm-msm@vger.kernel.org, 
 linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 Fabricio Akio <fabricioakio@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796349672; l=2150;
 i=fabricioakio@gmail.com; s=20260928; h=from:subject:message-id;
 bh=bsm9nUc6gVMFLbk/VTeaDZydFYLnj1XtIAdwkULhltQ=;
 b=Y+2zPx4Gxo+Vxn+XVVLxiz+cVk1ATo0nk6saoLcTrhqjHGItnyeTWZUJrKNRry4N1TEs3Bc9r
 4LDY+OujAJEC5/7v5oT2nQ0UNxO2Ebs1fH6YwOUEX4urG23M5a2TCPs
X-Developer-Key: i=fabricioakio@gmail.com; a=ed25519;
 pk=TlMUT8bPI/ZQzp2q24BIQTb2qSx/jdUTBlGEXIRCm54=
X-Endpoint-Received: by B4 Relay for fabricioakio@gmail.com/20260928 with auth_id=1076
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SDM630's SLIMbus NGD reports version 2.0.0. The driver handles it as
it does the versions it knows, so the binding gains the version as a
compatible with v2.1.0, the nearest of them, as its fallback, and
sdm630.dtsi gains the controller and its BAM, both disabled.

Tested on a Motorola Moto X4 (SDM630), whose board file is not in
mainline yet, on sdm660-mainline's kernel: the controller registers, the
board's codec gets its logical address and a stream plays. It needs
"slimbus: qcom-ngd-ctrl: Restore the interrupt and RX queue setup on
resume" to work past the controller's first runtime suspend:
https://lore.kernel.org/r/20261203-slim-ngd-resume-irq-v1-1-05a85b6da1fd@gmail.com

From the vendor's kernel, the addresses and interrupts, and the
execution environment:
https://github.com/LineageOS/android_kernel_motorola_msm8998/blob/ce9ea8f125c7302ae9b2fec84f23a69271e957c3/arch/arm/boot/dts/qcom/sdm630.dtsi#L921-L932
https://github.com/LineageOS/android_kernel_motorola_msm8998/blob/ce9ea8f125c7302ae9b2fec84f23a69271e957c3/drivers/slimbus/slim-msm-ngd.c#L1794
The two pipes are the ones its driver derives from the NGD's status
register, read on the phone:
https://github.com/LineageOS/android_kernel_motorola_msm8998/blob/ce9ea8f125c7302ae9b2fec84f23a69271e957c3/drivers/slimbus/slim-msm.c#L886-L887
and
https://github.com/LineageOS/android_kernel_motorola_msm8998/blob/ce9ea8f125c7302ae9b2fec84f23a69271e957c3/drivers/slimbus/slim-msm.c#L946-L948
The BAM's channel and execution-environment counts were read on the
phone.

Signed-off-by: Fabricio Akio <fabricioakio@gmail.com>
---
Fabricio Akio (2):
      dt-bindings: slimbus: qcom,slim-ngd: Add the SDM630's controller
      arm64: dts: qcom: sdm630: Add the SLIMbus controller

 .../devicetree/bindings/slimbus/qcom,slim-ngd.yaml | 10 ++++++---
 arch/arm64/boot/dts/qcom/sdm630.dtsi               | 26 ++++++++++++++++++++++
 2 files changed, 33 insertions(+), 3 deletions(-)
---
base-commit: 799dd936553182df5770dde7f38d94c8337df75a
change-id: 20261203-sdm630-slimbus-b8c9680100eb

Best regards,
--  
Fabricio Akio <fabricioakio@gmail.com>

