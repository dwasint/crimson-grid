
/obj/structure/retail
	/// Total tribute skimmed from this shop by an area controller. Exposed to the PC network below.
	var/tribute_paid = 0

/obj/structure/retail/proc/pc_tribute()
	return tribute_paid
