use plotters::prelude::*;
use serde::Deserialize;
use std::collections::BTreeMap;
use std::{env, fs, path::Path};

#[derive(Deserialize)]
struct BroadcastFile {
    transactions: Vec<Transaction>,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Transaction {
    function: Option<String>,
    arguments: Option<Vec<String>>,
}

struct DataPoint {
    ts: i64,
    index: f64,
    twavg: f64,
}

fn main() {
    let input_path = env::args().nth(1).unwrap_or_else(|| {
        eprintln!("Usage: beacon-grapher <input.json>");
        std::process::exit(1);
    });

    let content = fs::read_to_string(&input_path).expect("Failed to read input file");
    let broadcast: BroadcastFile = serde_json::from_str(&content).expect("Failed to parse JSON");

    // Group data by beacon name
    let mut beacons: BTreeMap<String, Vec<DataPoint>> = BTreeMap::new();

    for tx in &broadcast.transactions {
        let Some(func) = &tx.function else { continue };
        let Some(args) = &tx.arguments else { continue };

        if func.starts_with("initializeBeacon") && args.len() >= 4 {
            let name = &args[0];
            let ts: i64 = args[1].parse().expect("invalid timestamp");
            let index = args[2].parse::<f64>().expect("invalid index") / 1e18;
            let twavg = args[3].parse::<f64>().expect("invalid twavg") / 1e18;
            beacons.entry(name.clone()).or_default().push(DataPoint { ts, index, twavg });
        } else if func.starts_with("logUpdate") && args.len() >= 5 {
            let name = &args[0];
            let ts: i64 = args[1].parse().expect("invalid timestamp");
            let index = args[3].parse::<f64>().expect("invalid index") / 1e18;
            let twavg = args[4].parse::<f64>().expect("invalid twavg") / 1e18;
            beacons.entry(name.clone()).or_default().push(DataPoint { ts, index, twavg });
        }
    }

    // Filter empty beacons
    let beacons: Vec<_> = beacons.into_iter().filter(|(_, pts)| !pts.is_empty()).collect();
    if beacons.is_empty() {
        eprintln!("No beacon data found");
        std::process::exit(1);
    }

    // Calculate global Y range
    let (y_min, y_max) = beacons.iter().flat_map(|(_, pts)| pts).fold(
        (f64::MAX, f64::MIN),
        |(min, max), p| (min.min(p.index).min(p.twavg), max.max(p.index).max(p.twavg)),
    );
    let margin = (y_max - y_min) * 0.1;
    let y_range = (y_min - margin)..(y_max + margin);

    // Output path
    let stem = Path::new(&input_path).file_stem().and_then(|s| s.to_str()).unwrap_or("output");
    let output_path = format!("tools/beacon-grapher/output/{}.png", stem);
    fs::create_dir_all("tools/beacon-grapher/output").ok();

    // Draw charts
    let chart_height = 400u32;
    let total_height = chart_height * beacons.len() as u32;
    let root = BitMapBackend::new(&output_path, (1200, total_height)).into_drawing_area();
    root.fill(&WHITE).unwrap();

    let rows = root.split_evenly((beacons.len(), 1));

    for (i, (name, points)) in beacons.iter().enumerate() {
        let t_min = points.iter().map(|p| p.ts).min().unwrap();
        let t_max = points.iter().map(|p| p.ts).max().unwrap();

        let mut chart = ChartBuilder::on(&rows[i])
            .caption(format!("{} - Index", name), ("sans-serif", 20))
            .margin(5)
            .x_label_area_size(30)
            .y_label_area_size(50)
            .build_cartesian_2d(t_min..t_max, y_range.clone())
            .unwrap();

        chart.configure_mesh().draw().unwrap();

        let index_pts: Vec<_> = points.iter().map(|p| (p.ts, p.index)).collect();
        let twavg_pts: Vec<_> = points.iter().map(|p| (p.ts, p.twavg)).collect();

        chart
            .draw_series(LineSeries::new(index_pts, &BLUE))
            .unwrap()
            .label("Index")
            .legend(|(x, y)| PathElement::new([(x, y), (x + 20, y)], BLUE));

        chart
            .draw_series(LineSeries::new(twavg_pts, &RED))
            .unwrap()
            .label("TwAvg")
            .legend(|(x, y)| PathElement::new([(x, y), (x + 20, y)], RED));

        chart
            .configure_series_labels()
            .background_style(WHITE.mix(0.8))
            .border_style(BLACK)
            .draw()
            .unwrap();
    }

    root.present().unwrap();
    println!("Graph saved to {}", output_path);
}
