From: David Heidelberg <david@ixit.cz>
Subject: [PATCH 0/2] arm64: dts: qcom: sdm845: Fix battery minimum design
 voltages
Date: Tue, 08 Dec 2026 12:50:27 +0100
Message-Id: <20261208-sdm845-battery-min-voltage-fixes-v1-0-5146981795fd@ixit.cz>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBCF4auQWTtJKcWgVzEsSjvqGCmmU4mEc
 HdGXf55L98KQplJ4FytkGlm4Slp1IcKwt2nGyFHbbDGHmtrWpQ4dq7FwZdCecGRE87Ts3h9Xvl
 Dgl10xhE14dQ4UOaV6Teocun/Le/hQaF8Xdi2HVVy8pGEAAAA
X-Change-ID: 20261205-sdm845-battery-min-voltage-fixes-8d404ee3c934
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Joel Selvaraj <foss@joelselvaraj.com>, 
 Vinod Koul <vkoul@kernel.org>, Sumit Semwal <sumit.semwal@linaro.org>, 
 Amit Pundir <amit.pundir@linaro.org>, 
 Casey Connolly <casey.connolly@linaro.org>, 
 Casey Tunturi <casey@samaritansolutions.net>, 
 Alexander Martinz <amartinz@shiftphones.com>
Cc: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 phone-devel@vger.kernel.org, stable@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=781; i=david@ixit.cz;
 h=from:subject:message-id; bh=hjeCF5ZUCPbU3dbHvm+8QbG2FzhK+UcmIpzjlzzXtWo=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrF+8Ec14FEE0Yaa4CRQai4XwBNGvIYRPbwSfF/
 itTUScPIeCJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxfvBAAKCRBgAj/E00kg
 cn/BD/9bwJKqNwa3kxkxWS8Z7Pj54O9nzcjTfasDOxp6cAgCS0FvPxQ9I1spyrmqaF+VqOpkcUn
 p2hVPvS/xd0bxuvZ1LKdTzaYRBESUHZwZM358Fd7VISHSBYas6cQJt2ktRihmA219Dhro2kngbJ
 zu+rn1Ixr1ftpQ/lf8HXzFNCyFXunBtwB5cNWe/0WZRjA0ro6W6bs84jYqSupoLHj+0NnA4n55y
 VLJl6YFDwo5Y6QftBkpa0c2cKRvmbmpbEZaXZzf3o+N4Q9EIaV/Tgr1lrWBdJ4UN2zk7vJGCO2X
 VoUZm92bQWJra9akqB3p3ExdTd8E40VtyZfq9Ejq8610+vetCymkbRn9Av75o2P7aiznBUynh7Z
 MKbh27SLCFaGi3cbEN900M3My2wzqkcangXyVi/Pe/FtM7wYdP/IUXKSSVlOO2bVC5V/Dx71u3n
 nuaYPvyvJBiJFdhZg2fm922UrdO4zwgebQKna8NXPRBDqXYFqGsGAH6fTSeoiQcrGPbXXgnG4VQ
 GWIkWSNG2S8Ih0Oi097IDU7qXqngqa0y5NH57WYhwOkdokausKWZZsTnO7etT13eh3zCCq2QoyF
 ahm6Pzcvk1ez9hUKyYgmkm5qfh4nDjSZScmNH6vpXDv7+X6+7NzYe0TON4bcbyQrSONqS9YTHA1
 SueeAi+MtAGsFRg==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fix inaccurate voltage-min-design-microvolt values (3.6 V instead of the
real 3.2-3.3 V fuel gauge cutoff voltages).

Signed-off-by: David Heidelberg <david@ixit.cz>
---
David Heidelberg (2):
      arm64: dts: qcom: sdm845-google: Fix battery minimum design voltage
      arm64: dts: qcom: sdm845-shift-axolotl: Fix battery minimum design voltage

 arch/arm64/boot/dts/qcom/sdm845-google-blueline.dts   | 2 +-
 arch/arm64/boot/dts/qcom/sdm845-google-crosshatch.dts | 2 +-
 arch/arm64/boot/dts/qcom/sdm845-shift-axolotl.dts     | 2 +-
 3 files changed, 3 insertions(+), 3 deletions(-)
---
base-commit: 065bc586f60ad077f3887e9d1ebf3b8b9600aecf
change-id: 20261205-sdm845-battery-min-voltage-fixes-8d404ee3c934

Best regards,
--  
David Heidelberg <david@ixit.cz>

