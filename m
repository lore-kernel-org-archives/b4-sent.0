From: Liu Changjie <liuchangjie1228@gmail.com>
Subject: [PATCH 0/3] ARM: dts: rockchip: Add Tronlong TL3506-MiniEVM
 support
Date: Tue, 22 Dec 2026 23:54:26 +0800
Message-Id: <20261222-b4-tl3506-minievm-v1-0-c48bdb63d136@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/y2N2wqDMBBEf0X2uQsm3rC/UnzIZa1balqSVATx3
 5uoj2eYObNBIM8U4F5s4GnhwB+XQNwKMJNyT0K2iUGWshVSStQ1xnfVlC3O7JiWGTtDthd9ZZu
 6g7T7ehp5PZyP4eTw0y8yMYtyQ6tAqL1yZsrR5TtSR2vE60zAvv8BHI3m9qEAAAA=
X-Change-ID: 20261222-b4-tl3506-minievm-7ced9193d547
To: Heiko Stuebner <heiko@sntech.de>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Jonas Karlman <jonas@kwiboo.se>, linux-rockchip@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797954870; l=1684;
 i=liuchangjie1228@gmail.com; s=20261130; h=from:subject:message-id;
 bh=CBJRXoQo6kN8NjUpdoNOE0mLUD/NeKhL62fzDjHnmvU=;
 b=J5OpX0ncNSzCKBvxJL/3hnNiA5AxXw7wctGs/velklT0EB3J72usaNLmAJ9MNiR6K0UV3er8P
 /MhEapIwx4oDxM2Wyt4sBsGe5COYgaGo2a0Hm4tdWQBqS2QOnJXCdFU
X-Developer-Key: i=liuchangjie1228@gmail.com; a=ed25519;
 pk=i6BFrdiJNG0UOwuAiyXtF9ecxYEuqwWBjlQd1+CLrx4=
X-Endpoint-Received: by B4 Relay for liuchangjie1228@gmail.com/20261130 with auth_id=1931
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds support for the Tronlong TL3506-MiniEVM with an
RK3506J, 256 MiB of DDR3 and 256 MiB of SPI NAND. The patches are
based on linux-next next-20261221.

I booted the board with the vendor U-Boot and a built-in initramfs.
All three CPUs came online, Linux detected the SPI NAND, and the
115200 baud console worked across a warm reboot.

I wrote 32 MiB to a microSD card in SDR25 mode and verified the data
after remounting the filesystem read-only. I tested both Ethernet
ports by moving the cable from one to the other. Both negotiated
100 Mbps full duplex and sustained over 93 Mbit/s in each direction
with iperf3.

I pressed the Maskrom and user buttons and verified KEY_SETUP and
KEY_PROG1 events, respectively. I also saw the module and carrier
LEDs alternate every two seconds.

I used OpenAI Codex to map the board wiring, draft the patches and
commit messages, run builds and serial tests, and prepare this cover
letter. I reviewed all three patches.

---
Liu Changjie (3):
      dt-bindings: vendor-prefixes: Add Tronlong
      dt-bindings: arm: rockchip: Add Tronlong TL3506-MiniEVM
      ARM: dts: rockchip: Add Tronlong TL3506-MiniEVM

 .../devicetree/bindings/arm/rockchip.yaml          |   5 +
 .../devicetree/bindings/vendor-prefixes.yaml       |   2 +
 arch/arm/boot/dts/rockchip/Makefile                |   3 +-
 .../rockchip/rk3506j-tronlong-tl3506-minievm.dts   | 238 +++++++++++++++++++++
 4 files changed, 247 insertions(+), 1 deletion(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261222-b4-tl3506-minievm-7ced9193d547

Best regards,
--  
Liu Changjie <liuchangjie1228@gmail.com>

