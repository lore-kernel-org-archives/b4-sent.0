From: David Heidelberg <david@ixit.cz>
Subject: [PATCH 0/5] MAX17201 fixes for stable
Date: Tue, 08 Dec 2026 17:35:45 +0100
Message-Id: <20261208-max1720x-fixes-v1-0-8fd6760bc8dd@ixit.cz>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwML3dzECkNzI4MK3bTMitRi3WSjlBRjIwOTVDOzNCWgpoKiVLAEUE9
 0LIRfXJqUlZpcAjJFqbYWAKP0redyAAAA
X-Change-ID: 20261208-max1720x-fixes-c2dd3204e66f
To: Sebastian Reichel <sre@kernel.org>, 
 Dimitri Fedrau <dimitri.fedrau@liebherr.com>, 
 Dimitri Fedrau <dima.fedrau@gmail.com>, 
 Thomas Antoine <t.antoine@uclouvain.be>, 
 Matti Vaittinen <mazziesaccount@gmail.com>, 
 Linus Walleij <linusw@kernel.org>
Cc: Sebastian Reichel <sebastian.reichel@collabora.com>, 
 linux-pm@vger.kernel.org, stable@vger.kernel.org, 
 phone-devel@vger.kernel.org, David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=854; i=david@ixit.cz;
 h=from:subject:message-id; bh=nWboIrCOW8c1nNQUpAofAgKJ4DgyRHmDc5/pZhGED1c=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrGDHjKysAZM+GCEo4OxYJdKFJHT8yMtY6e15Gc
 gVpjptU7P+JAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxgx4wAKCRBgAj/E00kg
 ci+ID/97PNHd4sIePZ9G2FLi+iztk+5IP5++lymVW8L4ZlbdLs9hlT4t4+XnhZamEX3V5+VFLmd
 GLyFfk66uWzTT6KGZ0w1/eqVfB1XkxS50jN0OYdxh3x3aNrOI8WLRctELPrf57ejvIe3sSLnSyA
 o6sQjtBdxtIJOrgjwuYlBtNHLdkZRMHWt7CCUq7156WQdJ6JosfqJl15K5Bv3OFhSh1G+9Jx0xs
 /m59uOrOsf7jILmPfYAypzsZIwT+cbzcEbkRNjbl64zXyxORCCPKkS2pzWG3onljEuMLGdckZwu
 I3cGnG7Mru3lt6Ajcs24NpvOSqabpnbHl+lavRNtDsl2Q2pMdAbeQM9aJudyLXAXRaNACtJlnmD
 H8rTFbutfMts3ep+nngwNHpUbhnM4FMn8gGNeycYuq/cTcXhvZAXt5NzzjwaVTYEc5x+pnVawn5
 0+Tki0Gh9S0oBkEIDdiP540W8ov+ODUSxBOPIOdaYsgiBqsfxWWlRbLptq3/iGEMmktLDnDpSPe
 kqDuzK0jQP5RTSY+wBJtJaduSEYNPtOHiDWWAB6qClcHMvRj+0BT3jDNuJ9PcEe1KBWtmLF8CIb
 8mk2JhAnMo+pogZ6r6wMe6wh76jWZGPVCW5XRl4qrr5aFTZXmpA4oy6gFll2tEBdeI0Ul83dK8X
 XSRF214FZY8L8tA==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Various issues uncovered while testing Pixel 3.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
David Heidelberg (5):
      power: supply: core: report simple-battery temperatures in 0.1 deg C
      power: supply: max1720x: fix clearing health alert flags
      power: supply: max1720x: return -ENODATA when TTE or TTF is unavailable
      power: supply: max1720x: fix current overflow and capacity truncation
      power: supply: max1720x: use FullCapRep register for CHARGE_FULL

 drivers/power/supply/max1720x_battery.c  | 55 ++++++++++++++++++++------------
 drivers/power/supply/power_supply_core.c | 12 +++----
 2 files changed, 40 insertions(+), 27 deletions(-)
---
base-commit: 9506959bd8b31926e29de94eb4edadf4ff2b1653
change-id: 20261208-max1720x-fixes-c2dd3204e66f

Best regards,
--  
David Heidelberg <david@ixit.cz>

