use crate::catalog::{Blueprint, Tier1ArtSpec, Tier1ThemeSpec};
use crate::hardware::HardwareFacts;
use anyhow::{Context, Result};
use serde::Deserialize;

#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct BlueprintApiResponse {
    pub short_code: String,
    pub name: String,
    #[serde(default)]
    pub description: String,
    pub spec: Blueprint,
    #[serde(default)]
    pub tier1_art: Option<Tier1ArtSpec>,
    #[serde(default)]
    pub tier1_theme: Option<Tier1ThemeSpec>,
}

pub fn fetch_blueprint(api_url: &str, code: &str) -> Result<Blueprint> {
    let base = api_url.trim_end_matches('/');
    let url = format!("{}/api/blueprints/{}", base, code.trim());
    let resp: BlueprintApiResponse = ureq::get(&url)
        .call()
        .with_context(|| format!("Failed to fetch blueprint from {}", url))?
        .into_json()
        .context("Invalid JSON in blueprint API response")?;

    let mut bp = resp.spec;
    bp.short_code = Some(resp.short_code);
    if bp.name.is_empty() {
        bp.name = resp.name;
    }
    if bp.description.is_empty() {
        bp.description = resp.description;
    }
    if bp.tier1_art.is_none() {
        bp.tier1_art = resp.tier1_art;
    }
    if bp.tier1_theme.is_none() {
        bp.tier1_theme = resp.tier1_theme;
    }
    Ok(bp)
}

pub fn submit_hardware_facts(api_url: &str, facts: &HardwareFacts, matched_machine: Option<&str>, matched_quirks: &[String]) -> Result<()> {
    let base = api_url.trim_end_matches('/');
    let url = format!("{}/api/hardware-submissions", base);
    let pci_ids: Vec<String> = facts.pci_devices.iter().map(|d| d.id()).collect();
    ureq::post(&url)
        .send_json(ureq::json!({
            "sysVendor": facts.dmi.sys_vendor,
            "productName": facts.dmi.product_name,
            "pciIds": pci_ids,
            "matchedMachine": matched_machine,
            "matchedQuirks": matched_quirks,
        }))
        .with_context(|| format!("Failed to submit hardware facts to {}", url))?;
    Ok(())
}
