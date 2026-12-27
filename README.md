# WXS Joint Genotyping & ANNOVAR Pipeline

Modular Bash/Slurm workflow for cohort-level joint genotyping with **GATK** (`CombineGVCFs` → `GenotypeGVCFs`) followed by variant annotation with **ANNOVAR** (`table_annovar.pl`, `hg38`).

## Repository Structure

- `config/samples.example.tsv` — Example cohort manifest (`group`, `sample_id`, `gvcf_path`).
- `scripts/joint_genotyping_annovar.sh` — Slurm/Bash pipeline with input validation, resume-safe outputs, and environment variable overrides.
- `scripts/validate_samples.py` — Python manifest validator checking headers, duplicate IDs, file extensions, and optional `.g.vcf.gz`/`.tbi` existence on disk.

## Prerequisites

- Slurm workload manager
- Conda environment containing `gatk` and `perl`
- Reference genome FASTA (`hg38`) with index/dictionary files
- Local ANNOVAR installation with `humandb` (`refGeneWithVer`, `ensGene`)
- Input `.g.vcf.gz` files accompanied by `.tbi` indexes

## Usage

1. Copy `config/samples.example.tsv` to a local manifest (keep real cohorts out of version control) and update paths.
2. Validate the manifest before submitting:

```bash
python3 scripts/validate_samples.py config/samples.example.tsv
# Add --check-files on the cluster to verify GVCF and .tbi paths exist
Submit the job:

Bash
REF_FASTA=/path/to/genome.fa \
ANNOVAR_DIR=/path/to/annovar \
sbatch scripts/joint_genotyping_annovar.sh
