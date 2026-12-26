#!/bin/bash
#SBATCH -p par48-x
#SBATCH -J wxs_joint_annovar
#SBATCH -o logs/wxs_joint_annovar.%j.out
#SBATCH -e logs/wxs_joint_annovar.%j.err
#SBATCH -N 1
#SBATCH --cpus-per-task=16
#SBATCH --mem=64G
#SBATCH -t 24:00:00

set -euo pipefail

# --- Configuracao (ajuste via variaveis de ambiente ou edicao local) ---
SAMPLES_TSV="${SAMPLES_TSV:-config/samples.example.tsv}"
OUT_DIR="${OUT_DIR:-results/joint_annovar}"
REF_FASTA="${REF_FASTA:-/path/to/reference/genome.fa}"
ANNOVAR_DIR="${ANNOVAR_DIR:-/path/to/ANNOVAR/annovar}"
DB_DIR="${DB_DIR:-${ANNOVAR_DIR}/humandb}"
CONDA_ENV="${CONDA_ENV:-bioinfo2}"
JAVA_MEM="${JAVA_MEM:--Xmx48g}"
THREADS="${THREADS:-16}"

mkdir -p logs "${OUT_DIR}"

# --- Ativacao do ambiente ---
if command -v conda >/dev/null 2>&1; then
  eval "$(conda shell.bash hook)"
  conda activate "${CONDA_ENV}"
fi

# --- Validacoes basicas ---
[[ -f "${SAMPLES_TSV}" ]] || { echo "ERRO: TSV nao encontrado: ${SAMPLES_TSV}" >&2; exit 1; }
[[ -f "${REF_FASTA}" ]] || { echo "ERRO: FASTA de referencia nao encontrado: ${REF_FASTA}" >&2; exit 1; }
[[ -f "${ANNOVAR_DIR}/table_annovar.pl" ]] || { echo "ERRO: table_annovar.pl nao encontrado em ${ANNOVAR_DIR}" >&2; exit 1; }

# --- Funcao por grupo ---
run_group() {
  local group="$1"
  local combined_gvcf="${OUT_DIR}/${group}_combined.g.vcf.gz"
  local raw_vcf="${OUT_DIR}/${group}.vcf"
  local variant_args=()

  # Le amostras do grupo (ignora cabecalho e linhas vazias)
  while IFS=$'\t' read -r grp sample_id gvcf_path; do
    [[ "${grp}" == "group" || -z "${grp}" ]] && continue
    if [[ "${grp}" == "${group}" ]]; then
      [[ -f "${gvcf_path}" ]] || { echo "ERRO: GVCF ausente para ${sample_id}: ${gvcf_path}" >&2; exit 1; }
      variant_args+=(-V "${gvcf_path}")
    fi
  done < "${SAMPLES_TSV}"

  [[ "${#variant_args[@]}" -gt 0 ]] || { echo "ERRO: Nenhuma amostra encontrada para o grupo ${group}" >&2; exit 1; }

  echo "[$(date)] Grupo ${group}: ${#variant_args[@]} GVCFs carregados."

  if [[ ! -f "${combined_gvcf}" ]]; then
    gatk --java-options "${JAVA_MEM}" CombineGVCFs \
      -R "${REF_FASTA}" \
      "${variant_args[@]}" \
      -O "${combined_gvcf}"
  fi

  if [[ ! -f "${raw_vcf}" ]]; then
    gatk --java-options "${JAVA_MEM}" GenotypeGVCFs \
      -R "${REF_FASTA}" \
      -V "${combined_gvcf}" \
      -O "${raw_vcf}"
  fi

  perl "${ANNOVAR_DIR}/table_annovar.pl" \
    "${raw_vcf}" \
    "${DB_DIR}" \
    -buildver hg38 \
    -out "${OUT_DIR}/${group}" \
    -remove \
    -protocol refGeneWithVer,ensGene \
    -operation g,g \
    -nastring . \
    -vcfinput \
    -thread "${THREADS}"
}

# --- Execucao ---
run_group "ad_yes"
run_group "ad_no"

echo "[$(date)] Concluido. Arquivos em ${OUT_DIR}:"
ls -lh "${OUT_DIR}"/ad_*.vcf "${OUT_DIR}"/ad_*_multiano.txt 2>/dev/null || true
