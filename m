From: Dickson Wu <dickson.wu@certik.com>
Date: Sat, 05 Dec 2026 20:05:42 +0000
Subject: [PATCH 6.12.y] RDMA/irdma: avoid use-after-free in icrdma_remove
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-irdma-612-v1-1-1be6ab2e9d8c@certik.com>
X-B4-Tracking: v=1; b=H4sIAJVuFGsC/z2N2w6CMBBEf4Xss4u0EQj+ivGhl62s0UK6aDSEf
 7fVxLeZk5OZFYQSk8CxWiHRk4WnmIvaVeBGEy+E7HMH3ehO6aZFTv5uMGe0w6HvvW3DoANkf04
 U+PXdOkFXK12/4fzj8rBXcksZKqY1QmiTiW4sSCj6ZZpuWPj+fwDb9gH1CEuhnwAAAA==
X-Change-ID: 20261205-irdma-612-b9477db5f92f
In-Reply-To: <2026110441-support-onboard-d0bb@gregkh>
References: <2026110441-support-onboard-d0bb@gregkh>
To: stable@vger.kernel.org
Cc: Tatyana Nikolova <tatyana.e.nikolova@intel.com>, 
 Jason Gunthorpe <jgg@ziepe.ca>, Leon Romanovsky <leon@kernel.org>, 
 Shiraz Saleem <shiraz.saleem@intel.com>, 
 Mustafa Ismail <mustafa.ismail@intel.com>, gustavoars@kernel.org, 
 linux-rdma@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Guangshuo Li <lgs201920130244@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796501141; l=3621;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=fEesb8s96gA1PE1XV1ZRNC8oqcXRm5KAcQ64ABK0f2k=;
 b=UHzTHQtil0wqBZUfchn6GQE5DzIlt+oluqf4bjWlULor53+dJS6Jg/Yj0ZbupbFKPwgCoWWER
 tnP0UZenFwTA4psq1L4EL5IQ9Y1+vUMvfgQK/z/u10/5N8k7aTtWb3U
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Guangshuo Li <lgs201920130244@gmail.com>

commit 8a8088b899e4cdfe558428cd6113d45df81625be upstream.

icrdma_remove() dereferences iwdev after calling
irdma_ib_unregister_device():

  irdma_ib_unregister_device(iwdev)
    -> ib_unregister_device(&iwdev->ibdev)
      -> __ib_unregister_device()
        -> ib_dealloc_device()

irdma registers irdma_ib_dealloc_device() as the dealloc_driver
callback in its ib_device_ops. The RDMA core explicitly documents
ib_unregister_device() that when ops.dealloc_driver is used, ib_dev
will be freed upon return from the function.

The ib_device is embedded in struct irdma_device and iwdev itself was
allocated by ib_alloc_device(irdma_device, ibdev). Consequently, once
irdma_ib_unregister_device() returns, iwdev must no longer be
dereferenced.

However, icrdma_remove() currently accesses iwdev->rf afterwards when
deinitializing interrupts, destroying ah_tbl_lock, and freeing rf.
Although the final ib_device storage is released with kfree_rcu(), the
object lifetime has already ended and callers must not rely on the RCU
grace period to continue dereferencing iwdev.

Save iwdev->rf before unregistering the RDMA device and use the saved
pointer for the remaining cleanup.

This issue was found by manual code inspection.

Fixes: 8498a30e1b94 ("RDMA/irdma: Register auxiliary driver and implement private channel OPs")
Cc: stable@vger.kernel.org
Signed-off-by: Guangshuo Li <lgs201920130244@gmail.com>
Link: https://patch.msgid.link/20260914122840.1709743-1-lgs201920130244@gmail.com
Signed-off-by: Leon Romanovsky <leon@kernel.org>
[ adapted to 6.12.y: save the VSI number and keep filter removal order ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
In 6.12.y the Gen2 remove path is irdma_remove() in main.c, and
irdma_ib_dealloc_device() already tears down interrupts and frees rf
inside the unregister, so the only use of iwdev after
irdma_ib_unregister_device() is the VSI number passed to
ice_rdma_update_vsi_filter(). Save it first. Mainline moved the filter
update before the unregister in a separate IDC refactor (c24a65b6a27c);
this keeps the 6.12.y order.

Tested on v6.12.120:
- x86_64 allmodconfig W=1 build of drivers/infiniband/hw/irdma/main.o,
  base vs patched, no new warnings
- booted base and patched kernels under QEMU/KVM with ICE and irdma
  built in; both registered the InfiniBand class and the auxiliary
  driver. There is no ICE RDMA device in the guest, so the remove path
  itself was not exercised at runtime.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 drivers/infiniband/hw/irdma/main.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/infiniband/hw/irdma/main.c b/drivers/infiniband/hw/irdma/main.c
index 3f13200ff71b..7ec58c467e42 100644
--- a/drivers/infiniband/hw/irdma/main.c
+++ b/drivers/infiniband/hw/irdma/main.c
@@ -213,9 +213,10 @@ static void irdma_remove(struct auxiliary_device *aux_dev)
 							    adev);
 	struct ice_pf *pf = iidc_adev->pf;
 	struct irdma_device *iwdev = auxiliary_get_drvdata(aux_dev);
+	u16 vsi_num = iwdev->vsi_num;
 
 	irdma_ib_unregister_device(iwdev);
-	ice_rdma_update_vsi_filter(pf, iwdev->vsi_num, false);
+	ice_rdma_update_vsi_filter(pf, vsi_num, false);
 
 	pr_debug("INIT: Gen2 PF[%d] device remove success\n", PCI_FUNC(pf->pdev->devfn));
 }

---
base-commit: fa3ff5a9ce6f5ada4510bda0d8b891018a0be4b7
change-id: 20261205-irdma-612-b9477db5f92f

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

