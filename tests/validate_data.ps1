[CmdletBinding()]
param(
	[string]$DataDir = "",
	[string]$AssetsDir = "",
	[switch]$RunMutationCheck,
	[switch]$Quiet
)

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($DataDir)) {
	$DataDir = Join-Path $repoRoot "data"
}
if ([string]::IsNullOrWhiteSpace($AssetsDir)) {
	$AssetsDir = Join-Path $repoRoot "assets"
}

function Write-CheckLog {
	param([string]$Message, [string]$Color = "Gray")
	if (-not $Quiet) {
		Write-Host $Message -ForegroundColor $Color
	}
}

function Read-JsonFile {
	param([string]$Path)
	if (-not (Test-Path -LiteralPath $Path)) {
		throw "Missing required JSON file: $Path"
	}
	$raw = Get-Content -LiteralPath $Path -Raw -Encoding UTF8
	return [PSCustomObject]@{
		Raw  = $raw
		Data = ($raw | ConvertFrom-Json)
	}
}

function Clone-JsonBundle {
	param([hashtable]$RawMap)
	$cloned = @{}
	foreach ($k in $RawMap.Keys) {
		if ($null -ne $RawMap[$k]) {
			$cloned[$k] = ($RawMap[$k] | ConvertFrom-Json)
		} else {
			$cloned[$k] = $null
		}
	}
	return $cloned
}

function Test-PropertyExists {
	param($Obj, [string]$PropName)
	if ($null -eq $Obj) { return $false }
	return ($Obj.PSObject.Properties.Match($PropName).Count -gt 0)
}

function Invoke-DataValidation {
	param([hashtable]$Bundle)

	$errors = New-Object 'System.Collections.Generic.List[string]'
	$warnings = New-Object 'System.Collections.Generic.List[string]'

	# ------------------------------------------------------------
	# 1. Validate resources.json
	# ------------------------------------------------------------
	$resRoot = $Bundle["resources"]
	if ($null -eq $resRoot -or -not (Test-PropertyExists $resRoot "resources")) {
		$errors.Add("resources.json: missing top-level 'resources' array.")
		return [PSCustomObject]@{ Passed = $false; Errors = $errors.ToArray(); Warnings = $warnings.ToArray(); Summary = "Invalid resources.json" }
	}
	$resources = @($resRoot.resources)
	if ($resources.Count -ne 70) {
		$errors.Add("QA-D01: Expected 70 total resources, found $($resources.Count).")
	}

	$resById = @{}
	$baseResIds = New-Object 'System.Collections.Generic.HashSet[string]'
	foreach ($r in $resources) {
		$rid = [string]$r.id
		if ([string]::IsNullOrWhiteSpace($rid)) {
			$errors.Add("QA-D01: Found resource with empty id.")
			continue
		}
		if ($rid -cnotmatch '^[a-z][a-z0-9_]*$') {
			$errors.Add("QA-D01: Resource id '$rid' is not valid snake_case.")
		}
		if ($resById.ContainsKey($rid)) {
			$errors.Add("QA-D01: Duplicate resource id '$rid'.")
		} else {
			$resById[$rid] = $r
		}

		$isBase = [bool]$r.is_base
		$tier = [int]$r.tier
		if ($isBase) {
			[void]$baseResIds.Add($rid)
			if ($tier -ne 0) {
				$errors.Add("QA-D01: Base resource '$rid' must have tier == 0 (found tier=$tier).")
			}
		} else {
			if ($tier -eq 0) {
				$errors.Add("QA-D01: Non-base resource '$rid' must not have tier == 0.")
			}
		}

		$state = [string]$r.state
		if ($state -notin @("solid", "liquid", "gas")) {
			$errors.Add("QA-D01: Resource '$rid' has invalid state '$state'.")
		} elseif (Test-PropertyExists $r "transport_layer") {
			$expectedLayer = if ($state -eq "solid") { 1 } else { 0 }
			if ([int]$r.transport_layer -ne $expectedLayer) {
				$errors.Add("QA-D01: Resource '$rid' state '$state' requires transport_layer=$expectedLayer (found $($r.transport_layer)).")
			}
		}
	}

	if ($baseResIds.Count -ne 27) {
		$errors.Add("QA-D01: Expected exactly 27 base resources (is_base == true, tier == 0), found $($baseResIds.Count).")
	}
	if (-not $resById.ContainsKey("tin_ore") -or -not $resById.ContainsKey("lead_ore")) {
		$errors.Add("QA-D01: 'tin_ore' and 'lead_ore' must both exist as separate resources.")
	} elseif (-not ($resById["tin_ore"].is_base -and $resById["lead_ore"].is_base)) {
		$errors.Add("QA-D01: 'tin_ore' and 'lead_ore' must both be base resources.")
	}

	# ------------------------------------------------------------
	# 2. Validate tech_tree.json (first pass for cross-references)
	# ------------------------------------------------------------
	$techRoot = $Bundle["tech_tree"]
	$techNodes = @()
	$techById = @{}
	if ($null -eq $techRoot -or -not (Test-PropertyExists $techRoot "nodes")) {
		$errors.Add("tech_tree.json: missing top-level 'nodes' array.")
	} else {
		$techNodes = @($techRoot.nodes)
		if ($techNodes.Count -ne 34) {
			$errors.Add("TechTree: Expected 34 tech nodes, found $($techNodes.Count).")
		}
		foreach ($n in $techNodes) {
			$nid = [string]$n.node_id
			if ([string]::IsNullOrWhiteSpace($nid)) {
				$errors.Add("TechTree: Found node with empty node_id.")
				continue
			}
			if ($techById.ContainsKey($nid)) {
				$errors.Add("TechTree: Duplicate node_id '$nid'.")
			} else {
				$techById[$nid] = $n
			}
		}
	}

	# ------------------------------------------------------------
	# 3. Validate buildings.json
	# ------------------------------------------------------------
	$bldRoot = $Bundle["buildings"]
	$buildings = @()
	$bldById = @{}
	$gddCodes = New-Object 'System.Collections.Generic.HashSet[string]'

	if ($null -eq $bldRoot -or -not (Test-PropertyExists $bldRoot "buildings")) {
		$errors.Add("buildings.json: missing top-level 'buildings' array.")
	} else {
		$buildings = @($bldRoot.buildings)
		if ($buildings.Count -ne 90) {
			$errors.Add("QA-D03: Expected 90 building variants (building_id), found $($buildings.Count).")
		}

		foreach ($b in $buildings) {
			$bid = [string]$b.building_id
			$gcode = [string]$b.gdd_code
			if ([string]::IsNullOrWhiteSpace($bid)) {
				$errors.Add("QA-D03: Found building with empty building_id.")
				continue
			}
			if ($bldById.ContainsKey($bid)) {
				$errors.Add("QA-D03: Duplicate building_id '$bid'.")
			} else {
				$bldById[$bid] = $b
			}
			if ([string]::IsNullOrWhiteSpace($gcode)) {
				$errors.Add("QA-D03: Building '$bid' missing gdd_code.")
			} else {
				[void]$gddCodes.Add($gcode)
			}

			# Port limit check: ports_used <= (size * 4) / 2 except size==1 transport & C1
			$size = [int]$b.size
			$portsUsed = if (Test-PropertyExists $b "ports_used") { [int]$b.ports_used } else { 0 }
			$maxPorts = if (Test-PropertyExists $b "max_ports") { [int]$b.max_ports } else { 0 }
			$isTransportExempt = (Test-PropertyExists $b "is_transport_exempt") -and ([bool]$b.is_transport_exempt)

			if ($size -lt 1) {
				$errors.Add("QA-D07: Building '$bid' has invalid size '$size'.")
			} elseif ($bid -eq "C1") {
				$c1Limit = $size * 4
				if ($portsUsed -gt $c1Limit) {
					$errors.Add("QA-D07: Core 'C1' ports_used ($portsUsed) exceeds total edges ($c1Limit).")
				}
			} elseif ($size -eq 1 -and $isTransportExempt) {
				$tLimit = $size * 4
				if ($portsUsed -gt $tLimit) {
					$errors.Add("QA-D07: 1x1 transport '$bid' ports_used ($portsUsed) exceeds 4.")
				}
			} else {
				$halfLimit = [int](($size * 4) / 2)
				if ($portsUsed -gt $halfLimit) {
					$errors.Add("QA-D07: Building '$bid' (${size}x${size}) violates <=50% port limit: ports_used=$portsUsed > $halfLimit.")
				}
				if ($maxPorts -gt $halfLimit) {
					$errors.Add("QA-D07: Building '$bid' (${size}x${size}) max_ports=$maxPorts > $halfLimit.")
				}
			}
			if ($maxPorts -gt 0 -and $portsUsed -gt $maxPorts -and $bid -ne "C1") {
				$errors.Add("QA-D07: Building '$bid' ports_used ($portsUsed) > max_ports ($maxPorts).")
			}

			# Ghost resource IDs in build_cost, fuel_types, accepted_ammo, fluids, byproduct
			if (Test-PropertyExists $b "build_cost") {
				foreach ($costItem in @($b.build_cost)) {
					$cid = [string]$costItem.resource_id
					$camt = [int]$costItem.amount
					if (-not $resById.ContainsKey($cid)) {
						$errors.Add("QA-D04: Building '$bid' build_cost references ghost resource '$cid'.")
					}
					if ($camt -le 0) {
						$errors.Add("QA-D04: Building '$bid' build_cost '$cid' has non-positive amount $camt.")
					}
				}
			}
			if (Test-PropertyExists $b "fuel_types") {
				foreach ($fid in @($b.fuel_types)) {
					if (-not $resById.ContainsKey([string]$fid)) {
						$errors.Add("QA-D04: Building '$bid' fuel_types references ghost resource '$fid'.")
					}
				}
			}
			if (Test-PropertyExists $b "accepted_ammo") {
				foreach ($aid in @($b.accepted_ammo)) {
					if (-not $resById.ContainsKey([string]$aid)) {
						$errors.Add("QA-D04: Building '$bid' accepted_ammo references ghost resource '$aid'.")
					}
				}
			}
			if ((Test-PropertyExists $b "required_fluid_input") -and ($null -ne $b.required_fluid_input)) {
				$rfid = [string]$b.required_fluid_input.resource_id
				if (-not $resById.ContainsKey($rfid)) {
					$errors.Add("QA-D04: Building '$bid' required_fluid_input references ghost resource '$rfid'.")
				}
			}
			if (Test-PropertyExists $b "required_fluid_inputs") {
				foreach ($rf in @($b.required_fluid_inputs)) {
					$rfid = [string]$rf.resource_id
					if (-not $resById.ContainsKey($rfid)) {
						$errors.Add("QA-D04: Building '$bid' required_fluid_inputs references ghost resource '$rfid'.")
					}
				}
			}
			if (Test-PropertyExists $b "optional_boost_fluids") {
				foreach ($ob in @($b.optional_boost_fluids)) {
					$obid = [string]$ob.resource_id
					if (-not $resById.ContainsKey($obid)) {
						$errors.Add("QA-D04: Building '$bid' optional_boost_fluids references ghost resource '$obid'.")
					}
				}
			}
			if ((Test-PropertyExists $b "fluid_output_id") -and -not [string]::IsNullOrWhiteSpace([string]$b.fluid_output_id)) {
				$foid = [string]$b.fluid_output_id
				if (-not $resById.ContainsKey($foid)) {
					$errors.Add("QA-D04: Building '$bid' fluid_output_id references ghost resource '$foid'.")
				}
			}
			if ((Test-PropertyExists $b "byproduct") -and ($null -ne $b.byproduct)) {
				$bpid = [string]$b.byproduct.resource_id
				if (-not $resById.ContainsKey($bpid)) {
					$errors.Add("QA-D04: Building '$bid' byproduct references ghost resource '$bpid'.")
				}
			}

			# tech_node_id check
			$tnid = [string]$b.tech_node_id
			if ([string]::IsNullOrWhiteSpace($tnid) -or -not $techById.ContainsKey($tnid)) {
				$errors.Add("QA-D04: Building '$bid' references unknown tech_node_id '$tnid'.")
			}
		}

		if ($gddCodes.Count -ne 83) {
			$errors.Add("QA-D03: Expected 83 unique gdd_code entries, found $($gddCodes.Count).")
		}

		# Verify all 7 split pairs: V8, T1, T4, D2, T6, T7, T10 -> a/b
		$splitCodes = @("V8", "T1", "T4", "D2", "T6", "T7", "T10")
		foreach ($sc in $splitCodes) {
			$aId = "${sc}a"
			$bId = "${sc}b"
			if ($bldById.ContainsKey($sc)) {
				$errors.Add("QA-D03: Split code '$sc' must not exist as bare building_id; expected '$aId' and '$bId'.")
			}
			if (-not $bldById.ContainsKey($aId) -or -not $bldById.ContainsKey($bId)) {
				$errors.Add("QA-D03: Missing split variant pair for '$sc' (expected '$aId' and '$bId').")
			} else {
				if ([string]$bldById[$aId].gdd_code -ne $sc -or [string]$bldById[$bId].gdd_code -ne $sc) {
					$errors.Add("QA-D03: Split variants '$aId'/'$bId' must share gdd_code '$sc'.")
				}
			}
		}

		# Verify K3 and K6 rules
		if (-not $bldById.ContainsKey("K3")) {
			$errors.Add("QA-D08: Missing building K3.")
		} elseif ([bool]$bldById["K3"].requires_power -ne $false) {
			$errors.Add("QA-D08: K3 must have requires_power == false.")
		}

		if (-not $bldById.ContainsKey("K6")) {
			$errors.Add("QA-D08: Missing building K6.")
		} else {
			$k6 = $bldById["K6"]
			if ([bool]$k6.requires_power -ne $false) {
				$errors.Add("QA-D08: K6 must have requires_power == false (zero-softlock rule).")
			}
			if (-not (Test-PropertyExists $k6 "ratio_vs_k3") -or [math]::Abs([double]$k6.ratio_vs_k3 - 0.35) -gt 0.0001) {
				$errors.Add("QA-D08: K6 ratio_vs_k3 must be 0.35 (found '$($k6.ratio_vs_k3)').")
			}
			if ($bldById.ContainsKey("K3") -and (Test-PropertyExists $k6 "fluid_rate_per_s") -and (Test-PropertyExists $bldById["K3"] "fluid_rate_per_s")) {
				$k3Rate = [double]$bldById["K3"].fluid_rate_per_s
				$k6Rate = [double]$k6.fluid_rate_per_s
				if ($k3Rate -le 0 -or [math]::Abs(($k6Rate / $k3Rate) - 0.35) -gt 0.001) {
					$errors.Add("QA-D08: K6 fluid_rate_per_s ($k6Rate) / K3 ($k3Rate) != 0.35.")
				}
			}
		}
	}

	# ------------------------------------------------------------
	# 4. Validate biomes.json
	# ------------------------------------------------------------
	$bioRoot = $Bundle["biomes"]
	if ($null -eq $bioRoot -or -not (Test-PropertyExists $bioRoot "biomes")) {
		$errors.Add("biomes.json: missing top-level 'biomes' array.")
	} else {
		$biomes = @($bioRoot.biomes)
		if ($biomes.Count -ne 12) {
			$errors.Add("QA-D02: Expected 12 biomes, found $($biomes.Count).")
		}
		$biomeIds = New-Object 'System.Collections.Generic.HashSet[string]'
		$coveredBaseRes = New-Object 'System.Collections.Generic.HashSet[string]'
		foreach ($bio in $biomes) {
			$bid = [string]$bio.id
			if ([string]::IsNullOrWhiteSpace($bid) -or -not $biomeIds.Add($bid)) {
				$errors.Add("QA-D02: Invalid or duplicate biome id '$bid'.")
			}
			if (Test-PropertyExists $bio "signature_resources") {
				foreach ($srid in @($bio.signature_resources)) {
					if (-not $resById.ContainsKey([string]$srid)) {
						$errors.Add("QA-D02: Biome '$bid' signature_resources references unknown resource '$srid'.")
					}
				}
			}
			if (Test-PropertyExists $bio "deposits") {
				foreach ($dep in @($bio.deposits)) {
					$drid = [string]$dep.resource_id
					if (-not $resById.ContainsKey($drid)) {
						$errors.Add("QA-D02: Biome '$bid' deposit references unknown resource '$drid'.")
					} elseif ($baseResIds.Contains($drid)) {
						[void]$coveredBaseRes.Add($drid)
					}
					if (Test-PropertyExists $dep "extraction_buildings") {
						foreach ($eb in @($dep.extraction_buildings)) {
							if (-not $bldById.ContainsKey([string]$eb)) {
								$errors.Add("QA-D02: Biome '$bid' deposit '$drid' references unknown extraction building '$eb'.")
							}
						}
					}
				}
			}
		}

		foreach ($baseId in $baseResIds) {
			if (-not $coveredBaseRes.Contains($baseId)) {
				$errors.Add("QA-D02: Base resource '$baseId' is not covered by any biome deposit.")
			}
		}
	}

	# ------------------------------------------------------------
	# 5. Validate tech_tree.json cross-references & bijective building map
	# ------------------------------------------------------------
	$unlockedInTech = @{}
	foreach ($n in $techNodes) {
		$nid = [string]$n.node_id
		if ([string]::IsNullOrWhiteSpace($nid)) { continue }

		if (Test-PropertyExists $n "requires_nodes") {
			foreach ($req in @($n.requires_nodes)) {
				if (-not $techById.ContainsKey([string]$req)) {
					$errors.Add("TechTree: Node '$nid' requires unknown node '$req'.")
				}
			}
		}
		if (Test-PropertyExists $n "reveal_on_resources") {
			foreach ($rev in @($n.reveal_on_resources)) {
				if (-not $resById.ContainsKey([string]$rev)) {
					$errors.Add("TechTree: Node '$nid' reveal_on_resources references ghost resource '$rev'.")
				}
			}
		}
		if (Test-PropertyExists $n "unlock_cost") {
			foreach ($uc in @($n.unlock_cost)) {
				$ucRes = [string]$uc.resource_id
				$ucAmt = [int]$uc.amount
				if (-not $resById.ContainsKey($ucRes)) {
					$errors.Add("TechTree: Node '$nid' unlock_cost references ghost resource '$ucRes'.")
				}
				if ($ucAmt -le 0) {
					$errors.Add("TechTree: Node '$nid' unlock_cost '$ucRes' must be > 0 (found $ucAmt).")
				}
			}
		}
		if (Test-PropertyExists $n "unlocks_buildings") {
			foreach ($ub in @($n.unlocks_buildings)) {
				$ubId = [string]$ub
				if (-not $bldById.ContainsKey($ubId)) {
					$errors.Add("TechTree: Node '$nid' unlocks unknown building '$ubId'.")
				} elseif ($unlockedInTech.ContainsKey($ubId)) {
					$errors.Add("TechTree: Building '$ubId' mapped to multiple nodes ('$($unlockedInTech[$ubId])' and '$nid').")
				} else {
					$unlockedInTech[$ubId] = $nid
					if ([string]$bldById[$ubId].tech_node_id -ne $nid) {
						$errors.Add("TechTree: Building '$ubId' tech_node_id ('$($bldById[$ubId].tech_node_id)') != node '$nid'.")
					}
				}
			}
		}
	}
	foreach ($bid in $bldById.Keys) {
		if (-not $unlockedInTech.ContainsKey($bid)) {
			$errors.Add("TechTree: Building '$bid' is not mapped in any tech_tree node's unlocks_buildings.")
		}
	}

	# Tech tree DAG check
	$visitedTech = New-Object 'System.Collections.Generic.HashSet[string]'
	$tChanged = $true
	while ($tChanged) {
		$tChanged = $false
		foreach ($n in $techNodes) {
			$nid = [string]$n.node_id
			if ($visitedTech.Contains($nid)) { continue }
			$reqsOk = $true
			if (Test-PropertyExists $n "requires_nodes") {
				foreach ($req in @($n.requires_nodes)) {
					if (-not $visitedTech.Contains([string]$req)) { $reqsOk = $false; break }
				}
			}
			if ($reqsOk) {
				[void]$visitedTech.Add($nid)
				$tChanged = $true
			}
		}
	}
	if ($visitedTech.Count -ne $techNodes.Count) {
		$errors.Add("TechTree: Cycle or unreachable dependency detected ($($visitedTech.Count)/$($techNodes.Count) nodes reachable).")
	}

	# ------------------------------------------------------------
	# 6. Validate recipes.json, zero dead-ends & full T0-T3 DAG BFS
	# ------------------------------------------------------------
	$recRoot = $Bundle["recipes"]
	$recipes = @()
	if ($null -eq $recRoot -or -not (Test-PropertyExists $recRoot "recipes")) {
		$errors.Add("recipes.json: missing top-level 'recipes' array.")
	} else {
		$recipes = @($recRoot.recipes)
		if ($recipes.Count -eq 0) {
			$errors.Add("QA-D06: recipes.json has 0 recipes.")
		}

		$recIds = New-Object 'System.Collections.Generic.HashSet[string]'
		$consumedOrTerminal = New-Object 'System.Collections.Generic.HashSet[string]'

		foreach ($rc in $recipes) {
			$rcid = [string]$rc.recipe_id
			$rbid = [string]$rc.building_id
			if ([string]::IsNullOrWhiteSpace($rcid) -or -not $recIds.Add($rcid)) {
				$errors.Add("QA-D06: Invalid or duplicate recipe_id '$rcid'.")
			}
			if (-not $bldById.ContainsKey($rbid)) {
				$errors.Add("QA-D04: Recipe '$rcid' references unknown building_id '$rbid'.")
			}
			$inputs = @($rc.inputs)
			$outputs = @($rc.outputs)
			if ($inputs.Count -eq 0) {
				$errors.Add("QA-D06: Recipe '$rcid' has no inputs.")
			}
			if ($outputs.Count -eq 0) {
				$errors.Add("QA-D06: Recipe '$rcid' has no outputs.")
			}
			foreach ($inp in $inputs) {
				$irid = [string]$inp.resource_id
				if (-not $resById.ContainsKey($irid)) {
					$errors.Add("QA-D04: Recipe '$rcid' input references ghost resource '$irid'.")
				} else {
					[void]$consumedOrTerminal.Add($irid)
				}
				if ([int]$inp.amount -le 0) {
					$errors.Add("QA-D04: Recipe '$rcid' input '$irid' amount must be > 0.")
				}
			}
			foreach ($outp in $outputs) {
				$orid = [string]$outp.resource_id
				if (-not $resById.ContainsKey($orid)) {
					$errors.Add("QA-D04: Recipe '$rcid' output references ghost resource '$orid'.")
				}
				if ([int]$outp.amount -le 0) {
					$errors.Add("QA-D04: Recipe '$rcid' output '$orid' amount must be > 0.")
				}
			}
		}

		# Collect all non-recipe sinks (build_cost, fuel, ammo, fluids, tech unlock_cost)
		foreach ($b in $buildings) {
			if (Test-PropertyExists $b "build_cost") {
				foreach ($c in @($b.build_cost)) { [void]$consumedOrTerminal.Add([string]$c.resource_id) }
			}
			if (Test-PropertyExists $b "fuel_types") {
				foreach ($f in @($b.fuel_types)) { [void]$consumedOrTerminal.Add([string]$f) }
			}
			if (Test-PropertyExists $b "accepted_ammo") {
				foreach ($a in @($b.accepted_ammo)) { [void]$consumedOrTerminal.Add([string]$a) }
			}
			if ((Test-PropertyExists $b "required_fluid_input") -and ($null -ne $b.required_fluid_input)) {
				[void]$consumedOrTerminal.Add([string]$b.required_fluid_input.resource_id)
			}
			if (Test-PropertyExists $b "required_fluid_inputs") {
				foreach ($rf in @($b.required_fluid_inputs)) { [void]$consumedOrTerminal.Add([string]$rf.resource_id) }
			}
			if (Test-PropertyExists $b "optional_boost_fluids") {
				foreach ($ob in @($b.optional_boost_fluids)) { [void]$consumedOrTerminal.Add([string]$ob.resource_id) }
			}
		}
		foreach ($n in $techNodes) {
			if (Test-PropertyExists $n "unlock_cost") {
				foreach ($uc in @($n.unlock_cost)) { [void]$consumedOrTerminal.Add([string]$uc.resource_id) }
			}
		}

		# Zero dead-end products check
		foreach ($r in $resources) {
			$rid = [string]$r.id
			if (-not [bool]$r.is_base -and [int]$r.tier -lt 3) {
				if (-not $consumedOrTerminal.Contains($rid)) {
					$errors.Add("QA-D05: Crafted resource '$rid' (tier $($r.tier)) is a dead-end product (never consumed).")
				}
			}
		}
		foreach ($rc in $recipes) {
			foreach ($outp in @($rc.outputs)) {
				$orid = [string]$outp.resource_id
				if ($resById.ContainsKey($orid)) {
					$rObj = $resById[$orid]
					if (-not [bool]$rObj.is_base -and [int]$rObj.tier -lt 3 -and -not $consumedOrTerminal.Contains($orid)) {
						$errors.Add("QA-D05: Recipe '$($rc.recipe_id)' produces dead-end resource '$orid'.")
					}
				}
			}
		}

		# DAG BFS reachability from 21 base resources across T0 -> T3
		$reachRes = New-Object 'System.Collections.Generic.HashSet[string]'
		foreach ($bid in $baseResIds) { [void]$reachRes.Add($bid) }

		$reachNodes = New-Object 'System.Collections.Generic.HashSet[string]'
		$reachBlds = New-Object 'System.Collections.Generic.HashSet[string]'
		$firedRecs = New-Object 'System.Collections.Generic.HashSet[string]'

		$bfsChanged = $true
		while ($bfsChanged) {
			$bfsChanged = $false

			foreach ($n in $techNodes) {
				$nid = [string]$n.node_id
				if ($reachNodes.Contains($nid)) { continue }
				$ok = $true
				if (Test-PropertyExists $n "requires_nodes") {
					foreach ($req in @($n.requires_nodes)) {
						if (-not $reachNodes.Contains([string]$req)) { $ok = $false; break }
					}
				}
				if (-not $ok) { continue }
				if (Test-PropertyExists $n "reveal_on_resources") {
					foreach ($rev in @($n.reveal_on_resources)) {
						if (-not $reachRes.Contains([string]$rev)) { $ok = $false; break }
					}
				}
				if (-not $ok) { continue }
				if (Test-PropertyExists $n "unlock_cost") {
					foreach ($uc in @($n.unlock_cost)) {
						if (-not $reachRes.Contains([string]$uc.resource_id)) { $ok = $false; break }
					}
				}
				if ($ok) {
					[void]$reachNodes.Add($nid)
					$bfsChanged = $true
				}
			}

			foreach ($b in $buildings) {
				$bid = [string]$b.building_id
				if ($reachBlds.Contains($bid)) { continue }
				if (-not $reachNodes.Contains([string]$b.tech_node_id)) { continue }
				$ok = $true
				if (Test-PropertyExists $b "build_cost") {
					foreach ($c in @($b.build_cost)) {
						if (-not $reachRes.Contains([string]$c.resource_id)) { $ok = $false; break }
					}
				}
				if ($ok) {
					[void]$reachBlds.Add($bid)
					$bfsChanged = $true
				}
			}

			foreach ($rc in $recipes) {
				$rcid = [string]$rc.recipe_id
				if ($firedRecs.Contains($rcid)) { continue }
				if (-not $reachBlds.Contains([string]$rc.building_id)) { continue }
				$ok = $true
				foreach ($inp in @($rc.inputs)) {
					if (-not $reachRes.Contains([string]$inp.resource_id)) { $ok = $false; break }
				}
				if ($ok) {
					[void]$firedRecs.Add($rcid)
					foreach ($outp in @($rc.outputs)) {
						[void]$reachRes.Add([string]$outp.resource_id)
					}
					$bfsChanged = $true
				}
			}
		}

		if ($firedRecs.Count -ne $recipes.Count) {
			$unfired = @()
			foreach ($rc in $recipes) {
				if (-not $firedRecs.Contains([string]$rc.recipe_id)) { $unfired += [string]$rc.recipe_id }
			}
			$errors.Add("QA-D06: Recipe DAG cycle or unreachable recipes from 21 base resources: $($unfired -join ', ').")
		}
		if ($reachRes.Count -ne $resById.Count) {
			$unreachRes = @()
			foreach ($rid in $resById.Keys) {
				if (-not $reachRes.Contains($rid)) { $unreachRes += $rid }
			}
			$errors.Add("QA-D06: Unreachable resources from 21 base resources: $($unreachRes -join ', ').")
		}
		if ($reachBlds.Count -ne $bldById.Count) {
			$unreachBld = @()
			foreach ($bid in $bldById.Keys) {
				if (-not $reachBlds.Contains($bid)) { $unreachBld += $bid }
			}
			$errors.Add("QA-D06: Unreachable buildings in progression DAG: $($unreachBld -join ', ').")
		}
	}

	# ------------------------------------------------------------
	# 7. Optional Wave 2+ files (validated strictly if present)
	# ------------------------------------------------------------
	foreach ($optName in @("combat", "robots", "waves")) {
		if ($Bundle.ContainsKey($optName) -and $null -ne $Bundle[$optName]) {
			$optObj = $Bundle[$optName]
			if ($optName -eq "waves" -and (Test-PropertyExists $optObj "waves")) {
				$waveList = @($optObj.waves)
				if ($waveList.Count -eq 0) {
					$errors.Add("Optional waves.json exists but 'waves' array is empty.")
				}
			}
			if ($optName -eq "robots" -and (Test-PropertyExists $optObj "robots")) {
				foreach ($rob in @($optObj.robots)) {
					if ((Test-PropertyExists $rob "factory_id") -and -not $bldById.ContainsKey([string]$rob.factory_id)) {
						$errors.Add("Optional robots.json references unknown factory_id '$($rob.factory_id)'.")
					}
				}
			}
		}
	}
	if ($Bundle.ContainsKey("manifest") -and $null -ne $Bundle["manifest"]) {
		$man = $Bundle["manifest"]
		if (Test-PropertyExists $man "buildings") {
			foreach ($mb in @($man.buildings)) {
				$mbid = [string]$mb.building_id
				if (-not [string]::IsNullOrWhiteSpace($mbid) -and -not $bldById.ContainsKey($mbid)) {
					$errors.Add("Optional assets/MANIFEST.json references unknown building_id '$mbid'.")
				}
			}
		}
	}

	$summary = "Resources=$($resById.Count) (Base=$($baseResIds.Count)), Biomes=$($bioRoot.biomes.Count), Buildings=$($bldById.Count) (GDD=$($gddCodes.Count)), Recipes=$($recipes.Count), TechNodes=$($techById.Count)"
	return [PSCustomObject]@{
		Passed   = ($errors.Count -eq 0)
		Errors   = $errors.ToArray()
		Warnings = $warnings.ToArray()
		Summary  = $summary
	}
}

# ============================================================
# Load raw JSON files into memory (read-only)
# ============================================================
$rawMap = @{}
$requiredFiles = @{
	"resources" = (Join-Path $DataDir "resources.json")
	"biomes"    = (Join-Path $DataDir "biomes.json")
	"buildings" = (Join-Path $DataDir "buildings.json")
	"recipes"   = (Join-Path $DataDir "recipes.json")
	"tech_tree" = (Join-Path $DataDir "tech_tree.json")
}
foreach ($key in $requiredFiles.Keys) {
	$loaded = Read-JsonFile $requiredFiles[$key]
	$rawMap[$key] = $loaded.Raw
}

$optionalFiles = @{
	"combat"   = (Join-Path $DataDir "combat.json")
	"robots"   = (Join-Path $DataDir "robots.json")
	"waves"    = (Join-Path $DataDir "waves.json")
	"manifest" = (Join-Path $AssetsDir "MANIFEST.json")
}
foreach ($key in $optionalFiles.Keys) {
	if (Test-Path -LiteralPath $optionalFiles[$key]) {
		$loaded = Read-JsonFile $optionalFiles[$key]
		$rawMap[$key] = $loaded.Raw
	} else {
		$rawMap[$key] = $null
	}
}

Write-CheckLog "=== MInd Data Integrity Validator (QA-D01..D08) ===" "Cyan"
$realBundle = Clone-JsonBundle $rawMap
$realResult = Invoke-DataValidation $realBundle

if ($realResult.Passed) {
	Write-CheckLog "[PASS] Live data validation succeeded: $($realResult.Summary)" "Green"
} else {
	Write-CheckLog "[FAIL] Live data validation failed with $($realResult.Errors.Count) error(s):" "Red"
	foreach ($e in $realResult.Errors) {
		Write-Host "  - $e" -ForegroundColor Red
	}
	exit 1
}

# ============================================================
# Optional In-Memory Mutation Checks (-RunMutationCheck)
# ============================================================
if ($RunMutationCheck) {
	Write-CheckLog "`n=== Running In-Memory Mutation Checks (RED Proof, 0 disk writes) ===" "Cyan"
	$mutations = @(
		@{
			Name            = "Missing base resource (tin_ore set to is_base=false)"
			ExpectedPattern = "QA-D01"
			Mutate          = {
				param($b)
				foreach ($r in $b["resources"].resources) {
					if ($r.id -eq "tin_ore") { $r.is_base = $false; $r.tier = 1; break }
				}
			}
		},
		@{
			Name            = "Ghost ID in building build_cost (ong_ap_suat)"
			ExpectedPattern = "QA-D04"
			Mutate          = {
				param($b)
				$b["buildings"].buildings[1].build_cost += [PSCustomObject]@{ resource_id = "ong_ap_suat"; amount = 5 }
			}
		},
		@{
			Name            = "Port >50% violation (2x2 building K1 ports_used=5)"
			ExpectedPattern = "QA-D07"
			Mutate          = {
				param($b)
				foreach ($bld in $b["buildings"].buildings) {
					if ($bld.building_id -eq "K1") { $bld.ports_used = 5; break }
				}
			}
		},
		@{
			Name            = "Recipe cycle (steel <-> bronze cycle unreachable from base)"
			ExpectedPattern = "QA-D06"
			Mutate          = {
				param($b)
				foreach ($rc in $b["recipes"].recipes) {
					if ($rc.recipe_id -eq "m3_steel" -or $rc.recipe_id -eq "m3_steel_charcoal") {
						$rc.inputs = @([PSCustomObject]@{ resource_id = "bronze"; amount = 1 })
					}
					if ($rc.recipe_id -eq "m3_bronze") {
						$rc.inputs = @([PSCustomObject]@{ resource_id = "steel"; amount = 1 })
					}
				}
			}
		},
		@{
			Name            = "K6 yield/power mismatch (requires_power=true, ratio_vs_k3=0.50)"
			ExpectedPattern = "QA-D08"
			Mutate          = {
				param($b)
				foreach ($bld in $b["buildings"].buildings) {
					if ($bld.building_id -eq "K6") {
						$bld.requires_power = $true
						$bld.ratio_vs_k3 = 0.50
						break
					}
				}
			}
		}
	)

	$mutFailed = $false
	foreach ($m in $mutations) {
		$mutBundle = Clone-JsonBundle $rawMap
		& $m.Mutate $mutBundle
		$mutRes = Invoke-DataValidation $mutBundle
		$matchedErr = ($mutRes.Errors | Where-Object { $_ -match $m.ExpectedPattern } | Select-Object -First 1)
		if (-not $mutRes.Passed -and $null -ne $matchedErr) {
			Write-CheckLog "[PASS RED-PROOF] '$($m.Name)' caught ($matchedErr)" "Green"
		} else {
			Write-Host "[FAIL MUTATION] '$($m.Name)' did not produce expected error '$($m.ExpectedPattern)'!" -ForegroundColor Red
			$mutFailed = $true
		}
	}

	if ($mutFailed) {
		exit 1
	}
	Write-CheckLog "[PASS] All $($mutations.Count) in-memory mutation checks proved RED detection." "Green"
}

exit 0
