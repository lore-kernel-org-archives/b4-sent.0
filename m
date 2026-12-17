From: David Heidelberg <david@ixit.cz>
Subject: [PATCH RESEND v3 0/2] ccsify imx355 and imx258
Date: Thu, 17 Dec 2026 23:40:29 +0100
Message-Id: <20261217-imx355-ccsify-v3-0-b622a513b5c1@ixit.cz>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Dave Stevenson <dave.stevenson@raspberrypi.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: Jai Luthra <jai.luthra@ideasonboard.com>, linux-media@vger.kernel.org, 
 linux-kernel@vger.kernel.org, David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=966; i=david@ixit.cz;
 h=from:subject:message-id; bh=euxbKYk+nBnHPC0CiSxjippgMA8R4qOkrRMHD+ffXks=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrJGTsJWrvkuOVVfjgUECw6NkYbelHjfP1CREEm
 657xKeXy6eJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCayRk7AAKCRBgAj/E00kg
 cnOrD/9dn0duqcfzIVMh0fRNSScAOwwzM4/ksuPRmmwjBs6CLfLdA8H8Vc2bvr7L7ZM/1CsYkuM
 KrmeRr15mXe/1VdnSUkUsSK+m2M3z/efYkFR6p72Rch36Annshfy0pfnbxFru08/FYVHq7ptqgK
 gP5jx1Q+FPSn0qAgV4HYVUAHMJM6DcueNjJZzFHEp8W+TwMsKmePl3VnyxhOOF1cUk8j4KIG5ef
 dwVEmYUDU/tq37RjSaV3Bl6ku3k6QL9bP13igFqa2zWlfAotBTQtygNxCY+udOCup/Ip0MTmSKL
 jSDF4wxo9RUZTKpQzDCyqJdtGmvLoU8/l1GSWcRUZdHErXXo7gW8pFZg6x1nN2Lx7uhr0ANphQ7
 rWIKBG37Ja8SyBPXcpEi0xfZWC8nf859wRWxQI8RYl3+LFTGY0h1v2GaYl9AF4jmkgtEmoAo6YK
 TsxZahxPQG0Nka3WJ24eURWN9xseyL+Zyk9R+xdEjS6RtHeENnlxAs0dMaNx7IOA7q6d388VX+Z
 GOkQEKq9pKOLQ5lF7QdrOTwmF+fATmXQvhHddEbi/tNfwL7ZuC/L6BT/SKdAoB3KzBXmj6pKhbB
 rWy00BvY2JD8GrJ0edumyMhm/bpixjdzrbNeHhqWwxTB6XDbmjrwgfHv0AQX6iSfTdCpghEVDbq
 gQyVHwoGCprCRHw==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Makes grepping easy. Makes stuff more unified and deduplicated.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
Changes in v3:
- Use the ccs regs on imx258 too.
- Rebase on top of next-20261105.
- Link to v2: https://patch.msgid.link/20260827-imx355-ccsify-v2-1-3a97bc708315@ixit.cz

Changes in v2:
- Replaced all occurences with CCS ones.
- Link to v1: https://patch.msgid.link/20260819-imx355-ccsify-v1-1-0b6cef77e340@ixit.cz

---
David Heidelberg (2):
      media: imx355: Reuse existing CCS defines
      media: imx258: Reuse existing CCS defines

 drivers/media/i2c/imx258.c | 218 +++++++++++++++++++--------------------------
 drivers/media/i2c/imx355.c |  84 ++++++-----------
 2 files changed, 115 insertions(+), 187 deletions(-)
---
base-commit: ddfe51b0a0f5dc9e415cc2c8ad8db17532dd426b
change-id: 20260819-imx355-ccsify-856c850575f1

Best regards,
--
David Heidelberg <david@ixit.cz>
-- 
David Heidelberg <david@ixit.cz>

