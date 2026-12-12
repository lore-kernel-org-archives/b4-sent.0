From: Suyuan Wang <shyckless@gmail.com>
Subject: [PATCH wpan 0/2] ieee802154: adf7242, mcr20a: Fix the IRQ balance
 of start and stop
Date: Sat, 12 Dec 2026 13:50:03 +0000
Message-Id: <20261212-ieee802154-start-v1-0-ef74692a0b69@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAxRHWsC/yWMQQ6CMBAAv0L2bJPtqmj8ivGwtCush0q6RUkIf
 7fIcSaZWcAkqxjcmgWyfNT0nSr4QwNh4NSL01gZCKn15MmpiFyR/PnkrHAujiKH2CLy8YJQszH
 LU+f/8g7fkRM8dmtT95JQthus6w/+fKEgegAAAA==
X-Change-ID: 20261212-ieee802154-start-2dacd600a370
To: alex.aring@gmail.com, michael.hennerich@analog.com, 
 miquel.raynal@bootlin.com
Cc: edumazet@kernel.org, linux-kernel@vger.kernel.org, kuba@kernel.org, 
 andrew+netdev@lunn.ch, linux-wpan@vger.kernel.org, pabeni@redhat.com, 
 netdev@vger.kernel.org, davem@davemloft.net
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797083404; l=1096;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=VeXlpRGbILJFX6HySyUkWjsPC/N6p65KsWihNXXW8VQ=;
 b=5jdZg8rsf5687Jfn2qoAm9lYr3KTXqlD17WYxsGrtjq4dR9Ls/Tg0wvGmGc5Pg3NoYBsitIdh
 kcu2aGTiuXiCkUZZ1LqR53jSgkUXjAe2W4gMb3KZmVF3UAGyt2vkD9O
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

adf7242_start() and mcr20a_start() enable the interrupt and then do
more work that can fail. When opening the interface fails this way,
mac802154 does not call stop(), so the interrupt stays enabled and the
next start enables it again. Both patches undo the start on these
error paths.

mac802154 can also call stop() when the device is not started: the
scan cleanup stops the device again after the scan worker has already
stopped it, or after a failed start. Both drivers disable the interrupt
unconditionally in stop(), so after that the interrupt stays disabled.
Both patches make stop() return early in that case.

Found with a static analysis tool and checked by hand. Compile tested
on x86_64 (W=1); I don't have the hardware.

---
Suyuan Wang (2):
      ieee802154: adf7242: Undo a failed start and skip stop when not started
      ieee802154: mcr20a: Undo a failed start and skip stop when not started

 drivers/net/ieee802154/adf7242.c | 14 +++++++++++++-
 drivers/net/ieee802154/mcr20a.c  | 16 ++++++++++++++--
 2 files changed, 27 insertions(+), 3 deletions(-)

