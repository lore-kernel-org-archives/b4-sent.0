From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Date: Thu, 24 Dec 2026 18:05:58 +0200
Subject: [PATCH v2 2/5] regmap: Do not split noinc writes at the end of a
 window
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-regmap-drop-failed-write-v2-2-aa7db536fabd@ahmedabdelfattah.dev>
References: <20261224-regmap-drop-failed-write-v2-0-aa7db536fabd@ahmedabdelfattah.dev>
In-Reply-To: <20261224-regmap-drop-failed-write-v2-0-aa7db536fabd@ahmedabdelfattah.dev>
To: Mark Brown <broonie@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Danilo Krummrich <dakr@kernel.org>
Cc: Johan Hovold <johan@kernel.org>, driver-core@lists.linux.dev, 
 linux-kernel@vger.kernel.org, Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798128370; l=1788;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=ybB03vdxw+qr+z7OYwzdzSJGMC3e+KVggC5NYfgLOo0=;
 b=czb8ba0zkW6jX0w2FLMFVAwTIoDziozfhF+vgnJsW09G6KxgYOxV3esRq8IsnxZJZWUz1dvaT
 HfhVnI3r651DjjmtexJh47zxUXZP90NX4EIr0ACIDLa5aqTIQkmyUKW
X-Developer-Key: i=me@ahmedabdelfattah.dev; a=ed25519;
 pk=DHEHKU4PddrkJ/iYMZpwyyXsFyIQ6ySjTttKLrt9YqI=
X-Endpoint-Received: by B4 Relay for me@ahmedabdelfattah.dev/20261106 with auth_id=1438
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

_regmap_raw_write_impl() splits a write to a paged register if it goes
beyond the end of the window. It does this for noinc writes too, although
all their values go to the same register. If a noinc write has more values
than there are registers left in the window, the rest is written to the
registers that follow, on the next page. Their cached values are
overwritten as well.

Only split writes that increment the register. _regmap_select_page()
already gets this right since commit 05669b631707 ("regmap: fix page
selection for noinc writes").

Sashiko found this during review. I did not find a driver that uses noinc
writes on paged registers. The KUnit test added later in this series
covers it.

Fixes: cdf6b11daa77 ("regmap: Add regmap_noinc_write API")
Signed-off-by: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
---
 drivers/base/regmap/regmap.c | 7 +++++--
 1 file changed, 5 insertions(+), 2 deletions(-)

diff --git a/drivers/base/regmap/regmap.c b/drivers/base/regmap/regmap.c
index b6806187fa7f..74bf3b4df2bd 100644
--- a/drivers/base/regmap/regmap.c
+++ b/drivers/base/regmap/regmap.c
@@ -1749,8 +1749,11 @@ static int _regmap_raw_write_impl(struct regmap *map, unsigned int reg,
 		int win_offset = (reg - range->range_min) % range->window_len;
 		int win_residue = range->window_len - win_offset;
 
-		/* If the write goes beyond the end of the window split it */
-		while (val_num > win_residue) {
+		/*
+		 * If the write goes beyond the end of the window split it.
+		 * A noinc write stays at the same register.
+		 */
+		while (!noinc && val_num > win_residue) {
 			dev_dbg(map->dev, "Writing window %d/%zu\n",
 				win_residue, val_len / map->format.val_bytes);
 			ret = _regmap_raw_write_impl(map, reg, val,

-- 
2.55.0

