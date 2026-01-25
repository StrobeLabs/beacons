use anyhow::{Context, Result};
use chrono::{DateTime, TimeZone, Utc};
use plotters::prelude::*;
use serde::Deserialize;
use std::env;
use std::fs;
use std::path::Path;

#[derive(Deserialize)]
struct BroadcastFile {
    transactions: Vec<Transaction>,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Transaction {
    transaction_type: Option<String>,
    contract_name: Option<String>,
    function: Option<String>,
    arguments: Option<Vec<String>>,
}

struct InitialState {
    timestamp: DateTime<Utc>,
    index: f64,
    twavg: f64,
}

struct DataPoint {
    timestamp: DateTime<Utc>,
    measurement: f64,
    index: f64,
    twavg: f64,
}

fn parse_initial_state(args: &[String]) -> Result<InitialState> {
    if args.len() != 3 {
        anyhow::bail!("Expected 3 arguments for Logger constructor, got {}", args.len());
    }
    let unix_ts: i64 = args[0].parse().context("parsing initial timestamp")?;
    Ok(InitialState {
        timestamp: Utc.timestamp_opt(unix_ts, 0).single().context("invalid timestamp")?,
        index: args[1].parse::<f64>().context("parsing initial index")? / 1e18,
        twavg: args[2].parse::<f64>().context("parsing initial twavg")? / 1e18,
    })
}

fn parse_tuple(s: &str) -> Result<DataPoint> {
    let s = s.trim_matches(|c| c == '(' || c == ')');
    let parts: Vec<&str> = s.split(',').map(|p| p.trim()).collect();
    if parts.len() != 4 {
        anyhow::bail!("Expected 4 values in tuple, got {}", parts.len());
    }
    let unix_ts: i64 = parts[0].parse().context("parsing timestamp")?;
    Ok(DataPoint {
        timestamp: Utc.timestamp_opt(unix_ts, 0).single().context("invalid timestamp")?,
        measurement: parts[1].parse::<f64>().context("parsing measurement")? / 1e18,
        index: parts[2].parse::<f64>().context("parsing index")? / 1e18,
        twavg: parts[3].parse::<f64>().context("parsing twavg")? / 1e18,
    })
}

fn main() -> Result<()> {
    let args: Vec<String> = env::args().collect();

    let (input_path, output_path_owned);
    let output_path: &str;

    match args.len() {
        2 => {
            input_path = args[1].as_str();
            // Derive output name from input filename (e.g., run-latest.json -> run-latest.png)
            let input_stem = Path::new(input_path)
                .file_stem()
                .and_then(|s| s.to_str())
                .unwrap_or("beacon-graph");
            output_path_owned = format!("tools/beacon-grapher/output/{}.png", input_stem);
            output_path = &output_path_owned;
        }
        4 if args[2] == "-o" => {
            input_path = args[1].as_str();
            output_path_owned = args[3].clone();
            output_path = &output_path_owned;
        }
        _ => {
            eprintln!("Usage: beacon-grapher <input.json> [-o output.png]");
            std::process::exit(1);
        }
    };

    let content = fs::read_to_string(input_path)
        .with_context(|| format!("Failed to read {}", input_path))?;
    let broadcast: BroadcastFile = serde_json::from_str(&content)
        .context("Failed to parse JSON")?;

    // Parse logUpdate transactions
    let data: Vec<DataPoint> = broadcast
        .transactions
        .iter()
        .filter(|tx| tx.function.as_ref().map_or(false, |f| f.starts_with("logUpdate")))
        .filter_map(|tx| tx.arguments.as_ref()?.first())
        .map(|arg| parse_tuple(arg))
        .collect::<Result<Vec<_>>>()?;

    if data.is_empty() {
        anyhow::bail!("No logUpdate transactions found");
    }

    // Find Logger CREATE transaction for initial state
    // Use first data point's timestamp for the initial state (Logger constructor timestamp may be wrong)
    let first_data_ts = data.iter().map(|d| d.timestamp).min().unwrap();
    let initial_state = broadcast
        .transactions
        .iter()
        .find(|tx| {
            tx.transaction_type.as_deref() == Some("CREATE")
                && tx.contract_name.as_deref() == Some("Logger")
        })
        .and_then(|tx| tx.arguments.as_ref())
        .map(|args| parse_initial_state(args))
        .transpose()?
        .map(|mut s| {
            // Place initial state just before the first data point so it's visible
            s.timestamp = first_data_ts - chrono::Duration::seconds(1);
            s
        });

    // Ensure output directory exists
    if let Some(parent) = Path::new(output_path).parent() {
        fs::create_dir_all(parent)?;
    }

    // Calculate time range
    let t_min = initial_state
        .as_ref()
        .map(|s| s.timestamp)
        .into_iter()
        .chain(data.iter().map(|d| d.timestamp))
        .min()
        .unwrap();
    let t_max = data.iter().map(|d| d.timestamp).max().unwrap();

    let idx_min = initial_state
        .as_ref()
        .map(|s| s.index.min(s.twavg))
        .into_iter()
        .chain(data.iter().map(|d| d.index.min(d.twavg)))
        .fold(f64::INFINITY, f64::min);
    let idx_max = initial_state
        .as_ref()
        .map(|s| s.index.max(s.twavg))
        .into_iter()
        .chain(data.iter().map(|d| d.index.max(d.twavg)))
        .fold(f64::NEG_INFINITY, f64::max);
    let idx_margin = (idx_max - idx_min) * 0.1;

    // Create the chart
    let root = BitMapBackend::new(output_path, (1200, 800)).into_drawing_area();
    root.fill(&WHITE)?;

    let (upper, lower) = root.split_vertically(500);

    // Upper chart: Index and TwAvg
    {
        let mut chart = ChartBuilder::on(&upper)
            .caption("Index Movement", ("sans-serif", 24))
            .margin(10)
            .x_label_area_size(40)
            .y_label_area_size(60)
            .build_cartesian_2d(t_min..t_max, (idx_min - idx_margin)..(idx_max + idx_margin))?;

        chart.configure_mesh()
            .x_label_formatter(&|x| x.format("%b %d %H:%M").to_string())
            .x_desc("Time (UTC)")
            .y_desc("Index Value")
            .draw()?;

        let mut index_points: Vec<_> = initial_state
            .as_ref()
            .map(|s| (s.timestamp, s.index))
            .into_iter()
            .chain(data.iter().map(|d| (d.timestamp, d.index)))
            .collect();
        index_points.sort_by_key(|(t, _)| *t);

        let mut twavg_points: Vec<_> = initial_state
            .as_ref()
            .map(|s| (s.timestamp, s.twavg))
            .into_iter()
            .chain(data.iter().map(|d| (d.timestamp, d.twavg)))
            .collect();
        twavg_points.sort_by_key(|(t, _)| *t);

        chart
            .draw_series(LineSeries::new(index_points, &BLUE))?
            .label("Index")
            .legend(|(x, y)| PathElement::new(vec![(x, y), (x + 20, y)], BLUE));

        chart
            .draw_series(LineSeries::new(twavg_points, &RED))?
            .label("TwAvg Index")
            .legend(|(x, y)| PathElement::new(vec![(x, y), (x + 20, y)], RED));

        chart
            .configure_series_labels()
            .background_style(WHITE.mix(0.8))
            .border_style(BLACK)
            .draw()?;
    }

    // Lower chart: Measurement
    {
        let mut chart = ChartBuilder::on(&lower)
            .caption("Measurement", ("sans-serif", 24))
            .margin(10)
            .x_label_area_size(40)
            .y_label_area_size(60)
            .build_cartesian_2d(t_min..t_max, 0f64..1f64)?;

        chart.configure_mesh()
            .x_label_formatter(&|x| x.format("%b %d %H:%M").to_string())
            .x_desc("Time (UTC)")
            .y_desc("Measurement")
            .draw()?;

        chart
            .draw_series(LineSeries::new(
                data.iter().map(|d| (d.timestamp, d.measurement)),
                &GREEN.mix(0.4),
            ))?;

        chart
            .draw_series(
                data.iter().map(|d| Circle::new((d.timestamp, d.measurement), 3, GREEN.filled())),
            )?
            .label("Measurement")
            .legend(|(x, y)| Circle::new((x + 10, y), 3, GREEN.filled()));

        chart
            .configure_series_labels()
            .background_style(WHITE.mix(0.8))
            .border_style(BLACK)
            .draw()?;
    }

    root.present()?;
    println!("Graph saved to {}", output_path);

    Ok(())
}
