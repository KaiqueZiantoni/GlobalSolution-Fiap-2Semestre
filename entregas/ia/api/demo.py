"""Demonstração ao vivo: chama a API já rodando com os exemplos da pasta exemplos/.

Como usar (com a API rodando em outro terminal):
    python api/demo.py
"""
import json
from pathlib import Path

import requests

URL = "http://127.0.0.1:5000"
PASTA_EXEMPLOS = Path(__file__).resolve().parent / "exemplos"


def carregar(nome_arquivo):
    """Recebe o nome de um arquivo de exemplo e devolve o dicionário lido do JSON."""
    with open(PASTA_EXEMPLOS / nome_arquivo, encoding="utf-8") as arquivo:
        return json.load(arquivo)


def chamar(metodo, rota, corpo=None):
    """Faz a requisição, mostra o que foi enviado e o que voltou; não devolve nada."""
    resposta = requests.request(metodo, URL + rota, json=corpo, timeout=10)
    print(f"\n{metodo} {rota}  ->  {resposta.status_code}")
    print(json.dumps(resposta.json(), ensure_ascii=False, indent=2))


if __name__ == "__main__":
    baixo = carregar("paciente_baixo_risco.json")
    alto = carregar("paciente_alto_risco.json")

    chamar("GET", "/health")

    print("\n=== Paciente de BAIXO risco: 82 anos, com cuidador, registrou tudo na semana anterior ===")
    chamar("POST", "/adesao/risco", baixo)
    chamar("POST", "/adesao/taxa", baixo)

    print("\n=== Paciente de ALTO risco: 55 anos, 5 doses por dia, sem cuidador, 11 doses sem registro na semana anterior ===")
    chamar("POST", "/adesao/risco", alto)
    chamar("POST", "/adesao/taxa", alto)

    print("\n=== Perfil de um paciente pelas médias de 12 semanas ===")
    chamar("POST", "/paciente/perfil", carregar("perfil_paciente.json"))

    print("\n=== Entrada inválida: idade em texto e sem o campo sexo ===")
    invalido = dict(alto)
    invalido["idade"] = "cinquenta"
    del invalido["sexo"]
    chamar("POST", "/adesao/risco", invalido)
    invalido["sexo"] = "M"
    chamar("POST", "/adesao/risco", invalido)
