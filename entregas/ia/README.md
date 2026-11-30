# Tomei, Doutor · Parte de IA

Global Solution FIAP 2026/2 · Artificial Intelligence & Chatbot

Modelos de adesão a remédios para o app Tomei, Doutor: dados simulados com fontes reais, análise exploratória,
três modelos treinados e uma API Flask que os serve.

## O que tem aqui

```
dados/
  pacientes_semanas.csv        3.600 linhas (300 pacientes × 12 semanas), usado no treino
  regras_clima.json            regras de clima × remédio (as mesmas da parte de Python)
  fontes/                      dados reais usados na simulação (Censo 2022, PNS 2019, Open-Meteo 2025)
notebooks/
  01_geracao_dos_dados.ipynb   simula os pacientes e grava o CSV (semente 42)
  02_analise_exploratoria.ipynb
  03_classificacao_risco.ipynb modelo 1: risco de baixa adesão (classificação)
  04_agrupamento_perfis.ipynb  modelo 2: perfis de paciente (KMeans)
  05_regressao_taxa.ipynb      modelo 3 (opcional): taxa de adesão esperada (regressão)
modelos/
  risco_adesao.joblib          Pipeline da regressão logística (vencedora do notebook 03)
  perfis_paciente.joblib       Pipeline do KMeans + nome e descrição dos 4 perfis
  taxa_adesao.joblib           Pipeline da regressão linear (vencedora do notebook 05)
api/
  app.py                       API Flask
  demo.py                      roteiro da demonstração ao vivo
  exemplos/                    JSONs de baixo risco, alto risco e perfil
requirements.txt
integrantes.txt
```

## Como rodar

Precisa de **Python 3.12 ou mais novo**.

```bash
python -m venv .venv
.venv\Scripts\activate          # Windows
# source .venv/bin/activate     # Linux ou macOS
pip install -r requirements.txt
```

### Notebooks

```bash
jupyter notebook notebooks
```

Abra na ordem (01 a 05) e use **Restart & Run All**. O 01 regrava o CSV; os outros leem o CSV e regravam os modelos.

### API

```bash
python api/app.py
```

A API sobe em `http://127.0.0.1:5000`. Em outro terminal, com o ambiente ativado:

```bash
python api/demo.py
```

### Rotas

| Rota | Recebe | Devolve |
|---|---|---|
| `GET /health` | nada | `{"status": "ok", "modelos": {...}}` |
| `POST /adesao/risco` | as 17 colunas do paciente na semana | `{"baixa_adesao": true, "probabilidade": 0.85}` |
| `POST /paciente/perfil` | médias de 12 semanas: `idade`, `doses_por_dia`, `pct_por_conta`, `tem_cuidador`, `taxa_adesao` | `{"perfil": 0, "descricao": "muitas doses, pouca ajuda", "detalhe": "..."}` |
| `POST /adesao/taxa` | as mesmas 17 colunas do risco | `{"taxa_adesao": 0.71}` |

As 17 colunas da semana: `idade`, `sexo`, `tem_hipertensao`, `tem_diabetes`, `tem_asma`, `qtd_medicamentos`,
`doses_por_dia`, `pct_por_conta`, `tem_cuidador`, `semanas_de_uso`, `temp_max`, `temp_min`, `umidade_min`,
`uv_max`, `qtd_alertas_clima`, `adesao_anterior`, `sem_registro_anterior`.

Entrada inválida (JSON ausente, campo faltando, texto no lugar de número, valor fora da faixa ou incoerente)
devolve **erro 400** com a lista do que está errado.

Com curl (no PowerShell, use `curl.exe`):

```bash
curl -X POST http://127.0.0.1:5000/adesao/risco -H "Content-Type: application/json" --data @api/exemplos/paciente_alto_risco.json
```

No Insomnia ou Postman: método POST, corpo JSON, cole o conteúdo de um arquivo de `api/exemplos/`.

## Resultados

| Modelo | Tipo | Vencedor | Teste (75 pacientes nunca vistos) |
|---|---|---|---|
| Risco de baixa adesão | Classificação | Regressão logística | recall 0,80 · precisão 0,78 · F1 0,79 · ROC-AUC 0,90 |
| Perfis de paciente | Agrupamento | KMeans, k = 4 | silhueta 0,35 |
| Taxa de adesão | Regressão | Regressão linear | MAE 0,085 · R² 0,66 |

## Fontes dos dados reais

- IBGE, Censo Demográfico 2022, tabela SIDRA 9514 (idade e sexo, município de São Paulo)
- IBGE, Pesquisa Nacional de Saúde 2019, tabelas SIDRA 4419, 4488 e 4577 (hipertensão, diabetes e asma por idade, município de São Paulo)
- Open-Meteo, Historical Weather API e Historical Forecast API (clima diário de São Paulo em 2025)

O comportamento de adesão é simulado; as suposições estão listadas no notebook 01.
