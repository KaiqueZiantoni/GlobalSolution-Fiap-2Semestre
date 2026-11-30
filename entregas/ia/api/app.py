"""API do Tomei, Doutor: responde com os modelos de adesão treinados nos notebooks.

Rotas:
    GET  /health           -> confirma que a API está no ar
    POST /adesao/risco     -> risco de baixa adesão na semana (modelo de classificação)
    POST /paciente/perfil  -> perfil do paciente (modelo de agrupamento)
    POST /adesao/taxa      -> taxa de adesão esperada na semana (modelo de regressão, opcional)

Como rodar, a partir da pasta do projeto:
    python api/app.py
"""
from pathlib import Path

import joblib
import pandas as pd
from flask import Flask, jsonify, request

PASTA_MODELOS = Path(__file__).resolve().parent.parent / "modelos"

app = Flask(__name__)
app.json.ensure_ascii = False   # devolve acentos legíveis no JSON
app.json.sort_keys = False      # mantém a ordem dos campos na resposta

# Os modelos são carregados uma vez, quando a API sobe
modelo_risco = joblib.load(PASTA_MODELOS / "risco_adesao.joblib")
pacote_perfis = joblib.load(PASTA_MODELOS / "perfis_paciente.joblib")
caminho_taxa = PASTA_MODELOS / "taxa_adesao.joblib"
modelo_taxa = joblib.load(caminho_taxa) if caminho_taxa.exists() else None

LIMIAR_RISCO = 0.5

# Regras de validação de cada campo: (tipo, mínimo, máximo) ou ("texto", valores aceitos)
CAMPOS_SEMANA = {
    "idade": ("inteiro", 50, 120),
    "sexo": ("texto", ["F", "M"]),
    "tem_hipertensao": ("inteiro", 0, 1),
    "tem_diabetes": ("inteiro", 0, 1),
    "tem_asma": ("inteiro", 0, 1),
    "qtd_medicamentos": ("inteiro", 1, 30),
    "doses_por_dia": ("inteiro", 1, 40),
    "pct_por_conta": ("numero", 0, 1),
    "tem_cuidador": ("inteiro", 0, 1),
    "semanas_de_uso": ("inteiro", 1, 520),
    "temp_max": ("numero", -10, 50),
    "temp_min": ("numero", -10, 50),
    "umidade_min": ("numero", 0, 100),
    "uv_max": ("numero", 0, 20),
    "qtd_alertas_clima": ("inteiro", 0, 200),
    "adesao_anterior": ("numero", 0, 1),
    "sem_registro_anterior": ("inteiro", 0, 2000),
}

# No perfil os valores são médias de 12 semanas, então podem ter casas decimais
CAMPOS_PERFIL = {
    "idade": ("numero", 50, 120),
    "doses_por_dia": ("numero", 1, 40),
    "pct_por_conta": ("numero", 0, 1),
    "tem_cuidador": ("numero", 0, 1),
    "taxa_adesao": ("numero", 0, 1),
}


def validar_campo(nome, valor, regra):
    """Recebe o nome do campo, o valor enviado e a regra; devolve uma mensagem de erro ou None se estiver ok."""
    tipo = regra[0]
    if tipo == "texto":
        if valor not in regra[1]:
            return f"{nome} deve ser um destes valores: {', '.join(regra[1])}."
        return None
    # bool é subtipo de int em Python; aqui true/false não vale como número
    if isinstance(valor, bool) or not isinstance(valor, (int, float)):
        return f"{nome} deve ser um número."
    if tipo == "inteiro" and not float(valor).is_integer():
        return f"{nome} deve ser um número inteiro."
    minimo, maximo = regra[1], regra[2]
    if not minimo <= valor <= maximo:
        return f"{nome} deve estar entre {minimo} e {maximo}."
    return None


def validar_entrada(regras):
    """Lê o JSON da requisição e valida contra as regras.

    Recebe o dicionário de regras dos campos.
    Devolve (dados, None) quando está tudo certo ou (None, resposta_de_erro_400) quando não está.
    """
    dados = request.get_json(silent=True)
    if not isinstance(dados, dict):
        return None, (jsonify({"erro": "Envie um objeto JSON no corpo da requisição, com Content-Type: application/json."}), 400)

    ausentes = [campo for campo in regras if campo not in dados]
    if ausentes:
        return None, (jsonify({"erro": "Campos ausentes.", "campos": ausentes}), 400)

    problemas = []
    for campo, regra in regras.items():
        mensagem = validar_campo(campo, dados[campo], regra)
        if mensagem:
            problemas.append(mensagem)
    if problemas:
        return None, (jsonify({"erro": "Valores inválidos.", "detalhes": problemas}), 400)

    return {campo: dados[campo] for campo in regras}, None


def validar_coerencia_semana(dados):
    """Confere regras que envolvem mais de um campo; devolve uma lista de mensagens (vazia se estiver ok)."""
    problemas = []
    if dados["temp_min"] > dados["temp_max"]:
        problemas.append("temp_min não pode ser maior que temp_max.")
    if dados["sem_registro_anterior"] > 7 * dados["doses_por_dia"]:
        problemas.append("sem_registro_anterior não pode passar de 7 × doses_por_dia (doses previstas na semana).")
    return problemas


def ler_semana():
    """Valida a entrada das rotas que recebem uma semana do paciente; devolve (DataFrame, None) ou (None, erro)."""
    dados, erro = validar_entrada(CAMPOS_SEMANA)
    if erro:
        return None, erro
    problemas = validar_coerencia_semana(dados)
    if problemas:
        return None, (jsonify({"erro": "Valores incoerentes.", "detalhes": problemas}), 400)
    return pd.DataFrame([dados]), None


@app.get("/health")
def health():
    """Confirma que a API está no ar e quais modelos foram carregados."""
    return jsonify({"status": "ok",
                    "modelos": {"risco": True, "perfil": True, "taxa": modelo_taxa is not None}})


@app.post("/adesao/risco")
def prever_risco():
    """Recebe as colunas do paciente na semana e devolve se ele tende a registrar menos de 80% das doses."""
    entrada, erro = ler_semana()
    if erro:
        return erro
    probabilidade = float(modelo_risco.predict_proba(entrada)[0][1])
    return jsonify({"baixa_adesao": probabilidade >= LIMIAR_RISCO, "probabilidade": round(probabilidade, 2)})


@app.post("/paciente/perfil")
def prever_perfil():
    """Recebe as médias de 12 semanas do paciente e devolve o número, o nome e a descrição do perfil."""
    dados, erro = validar_entrada(CAMPOS_PERFIL)
    if erro:
        return erro
    entrada = pd.DataFrame([dados])[pacote_perfis["colunas"]]
    perfil = int(pacote_perfis["modelo"].predict(entrada)[0])
    return jsonify({"perfil": perfil,
                    "descricao": pacote_perfis["perfis"][perfil]["descricao"],
                    "detalhe": pacote_perfis["perfis"][perfil]["detalhe"]})


@app.post("/adesao/taxa")
def prever_taxa():
    """Recebe as colunas do paciente na semana e devolve a taxa de adesão esperada (0 a 1)."""
    if modelo_taxa is None:
        return jsonify({"erro": "Modelo de taxa de adesão não encontrado. Rode o notebook 05."}), 503
    entrada, erro = ler_semana()
    if erro:
        return erro
    taxa = float(modelo_taxa.predict(entrada)[0])
    taxa = min(max(taxa, 0.0), 1.0)
    return jsonify({"taxa_adesao": round(taxa, 2)})


@app.errorhandler(404)
def rota_nao_encontrada(_erro):
    """Devolve JSON quando a rota não existe."""
    return jsonify({"erro": "Rota não encontrada. Use /health, /adesao/risco, /paciente/perfil ou /adesao/taxa."}), 404


@app.errorhandler(405)
def metodo_nao_permitido(_erro):
    """Devolve JSON quando o método HTTP não é aceito pela rota."""
    return jsonify({"erro": "Método não permitido nesta rota. As rotas de previsão aceitam POST; /health aceita GET."}), 405


if __name__ == "__main__":
    app.run(host="127.0.0.1", port=5000, debug=False)
