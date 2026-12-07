From: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
Subject: [PATCH 0/2] Describe the PCIe M.2 connectors on the Lenovo
 ThinkPad T14s
Date: Mon, 07 Dec 2026 20:08:20 +0530
Message-Id: <20261207-pci-m2-glymur-dts-v1-0-adf125da736d@oss.qualcomm.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQ6CQAxA4auQrm0ylB8dr2JcwFCgRpBMgUAId
 2eE5bd4bwNlL6zwjDbwPIvKrw+IbxG4tugbRqmCgQzlMZk7Dk6wI2y+azd5rEbFjMlaTh82IQO
 hGzzXspzP1/uyTuWH3fgfwb4f7bEf53UAAAA=
X-Change-ID: 20261207-pci-m2-glymur-dts-5e299e489320
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 Hans de Goede <johannes.goede@oss.qualcomm.com>, 
 Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1499;
 i=manivannan.sadhasivam@oss.qualcomm.com; h=from:subject:message-id;
 bh=xrrek5twwe35hZhwKKuSyW3xXbuHgRy0eiVhbOlLqaE=;
 b=owEBbQGS/pANAwAKAVWfEeb+kc71AcsmYgBrFsTeM3LQjRcfsiQLjrZGxIYu1gNzdzvj7+Xvt
 9+v8fBoBUyJATMEAAEKAB0WIQRnpUMqgUjL2KRYJ5dVnxHm/pHO9QUCaxbE3gAKCRBVnxHm/pHO
 9eilB/9TLWZRU5b7wxRS9gFtukZYD5MXHeyGmkmFt7a0TsnUED2YMtMCEdkTR65IxRPv/f8qPJ+
 YGlCkJjBNFDLVK3Ir6lu+Pm7kXRvZApYn2lcL0K2JB8Nkm6Cetmj7gorcICc0i/5a+WxLmiKWZc
 hyqMJBQorAuImUezuU55zO1JB8Q9RSifY+Fl9okdFMo1KiRoPixeU/Ox7uO+csj+OvBnzUUDT46
 xgbHB76yve7U7hqn8w8/BTYtiFgUc4NVfdqzxG27NOKpTlfIhjuzOgjGFP+noMMCRMgnN6sOcCs
 a5copFWfDC7NplMDnkTEk0qUHgCrtMW0aY7zBBfr0j+Vu8EA
X-Developer-Key: i=manivannan.sadhasivam@oss.qualcomm.com; a=openpgp;
 fpr=C668AEC3C3188E4C611465E7488550E901166008
X-Endpoint-Received: by B4 Relay for manivannan.sadhasivam@oss.qualcomm.com/default with auth_id=461
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi,

This series describes the two PCIe M.2 connectors present on the Lenovo
ThinkPad T14s (X1E78100).

The first patch adds the M.2 Mechanical Key M connector used to connect the
NVMe SSD over PCIe 6a. The second patch adds the soldered down M.2 1620 LGA
connector used for the WCN WiFi/BT module over PCIe 4. Even though the 1620
LGA form factor is not defined in the M.2 spec, it closely resembles the Key E
connector by supporting both WiFi and BT interfaces, so it falls back to the
Key E compatible.

Both connectors are modeled using the PCIe M.2 connector bindings and are
wired to their respective Root Ports through the OF graph.

Dependency
==========

This series depends on the PCIe M.2 connector bindings and the
qcom,pcie-m2-1620-lga-connector compatible, both of which are already in
linux-next. Hence, it is based on linux-next/master.

Signed-off-by: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
---
Manivannan Sadhasivam (2):
      arm64: dts: qcom: x1e78100-lenovo-thinkpad-t14s: Describe the PCIe M.2 Key M connector
      arm64: dts: qcom: x1e78100-lenovo-thinkpad-t14s: Describe PCIe M.2 1620 LGA connector

 .../dts/qcom/x1e78100-lenovo-thinkpad-t14s.dtsi    | 123 ++++++++++++++++++++-
 1 file changed, 121 insertions(+), 2 deletions(-)
---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261207-pci-m2-glymur-dts-5e299e489320

Best regards,
--  
மணிவண்ணன் சதாசிவம்

