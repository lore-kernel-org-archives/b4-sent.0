From: Han Gao <gaohan@iscas.ac.cn>
Date: Thu, 17 Dec 2026 05:45:11 +0800
Subject: [PATCH iwl-net] ixgbe: don't check FWSM.FW_VAL on X520-T2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-b4-ixgbe-fwsm-v1-1-b73c4a5096c9@iscas.ac.cn>
X-B4-Tracking: v=1; b=H4sIAGYGI2sC/x3MQQ5AMBBA0avIrE2iowhXEQt0yiSUtIJE3F1j+
 Rb/PxDYCwdokgc8nxJkcxEqTWCcezcxiokGyqhUpCocNMo9DYz2CivWRhvqiyyvK4LY7J6t3P+
 vBbkWdHxA974fFpmNx2gAAAA=
X-Change-ID: 20261217-b4-ixgbe-fwsm-9d4d2a503972
To: Tony Nguyen <anthony.l.nguyen@intel.com>, 
 Przemek Kitszel <przemyslaw.kitszel@intel.com>, 
 Jacob Keller <jacob.e.keller@intel.com>, 
 Alexander Lobakin <aleksander.lobakin@intel.com>, 
 Maciej Fijalkowski <maciej.fijalkowski@intel.com>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Sebastian Basierski <sebastianx.basierski@intel.com>
Cc: intel-wired-lan@lists.osuosl.org, netdev@vger.kernel.org, 
 Han Gao <rabenda.cn@gmail.com>, stable@vger.kernel.org, 
 Han Gao <gaohan@iscas.ac.cn>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797457516; l=2102;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=n/pkV9TPQEp7rSGdEl2oAewwvcYjwxje7e6iaaqcJsA=;
 b=H3HPIJrivQMekCAYqykI4Za4bOUV7/SjpkJV+qyGzpgQcDiWAsp8GuToDQVx+FZWpu3E6auPz
 ASgIy3yt/Z9A61FYV4uSgVI+WqtTRCPF6wjCREAPvJC4iA9sQctVtDb
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The X520-T2 (device ID 0x151c) has no manageability firmware. FWSM
reads 0x00000000, so ixgbe_check_fw_error() warns from the service task
about every two seconds per port:

  ixgbe 0000:03:00.0: Warning firmware error detected FWSM: 0x00000000

Skip the FW_VAL check for this device ID, as already done for E610.

Tested on X520-T2 E10G42BT, PBA E95990-004, subsystem 8086:a02c.

Fixes: 59dd45d550c5 ("ixgbe: firmware recovery mode")
Closes: https://bugzilla.kernel.org/show_bug.cgi?id=207555
Cc: stable@vger.kernel.org
Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 drivers/net/ethernet/intel/ixgbe/ixgbe_main.c | 10 ++++++++--
 1 file changed, 8 insertions(+), 2 deletions(-)

diff --git a/drivers/net/ethernet/intel/ixgbe/ixgbe_main.c b/drivers/net/ethernet/intel/ixgbe/ixgbe_main.c
index b9496f0bee1312499f28c2f3c24fcff9a1e66e0d..d4c8cbde2257242ec75aee431666e7038d9deccc 100644
--- a/drivers/net/ethernet/intel/ixgbe/ixgbe_main.c
+++ b/drivers/net/ethernet/intel/ixgbe/ixgbe_main.c
@@ -8610,15 +8610,21 @@ static int ixgbe_check_fw_api_mismatch(struct ixgbe_adapter *adapter)
 static bool ixgbe_check_fw_error(struct ixgbe_adapter *adapter)
 {
 	struct ixgbe_hw *hw = &adapter->hw;
+	bool check_fw_val;
 	u32 fwsm;
 	int err;
 
 	/* read fwsm.ext_err_ind register and log errors */
 	fwsm = IXGBE_READ_REG(hw, IXGBE_FWSM(hw));
 
-	/* skip if E610's FW is reloading, warning in that case may be misleading */
+	/* E610 FW clears FW_VAL while it reloads. The X520-T2 has no
+	 * manageability firmware to set FW_VAL.
+	 */
+	check_fw_val = hw->mac.type != ixgbe_mac_e610 &&
+		       hw->device_id != IXGBE_DEV_ID_82599_T3_LOM;
+
 	if (fwsm & IXGBE_FWSM_EXT_ERR_IND_MASK ||
-	    (!(fwsm & IXGBE_FWSM_FW_VAL_BIT) && !(hw->mac.type == ixgbe_mac_e610)))
+	    (check_fw_val && !(fwsm & IXGBE_FWSM_FW_VAL_BIT)))
 		e_dev_warn("Warning firmware error detected FWSM: 0x%08X\n",
 			   fwsm);
 

---
base-commit: f998ab28f0c6bbb102422bdec090ed008ddc5103
change-id: 20261217-b4-ixgbe-fwsm-9d4d2a503972

Best regards,
-- 
Han Gao <gaohan@iscas.ac.cn>

