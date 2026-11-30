"""Pacientes e remédios: listar pacientes, ver os remédios de um paciente e adicionar um remédio."""
import dados

NOME_CONDICAO = {"HIPERTENSAO": "hipertensão", "DIABETES": "diabetes", "ASMA": "asma"}


def descrever_cuidador(cuidadores, id_cuidador):
    """Recebe a lista de cuidadores e o id do cuidador; devolve um texto como 'Ana Souza (filha)'."""
    if id_cuidador is None:
        return "sem cuidador cadastrado"
    cuidador = dados.buscar_por_id(cuidadores, id_cuidador)
    if cuidador is None:
        return "cuidador não encontrado"
    return f"{cuidador['nome']} ({cuidador['parentesco']})"


def descrever_condicoes(paciente):
    """Recebe um paciente e devolve as condições em texto, separadas por vírgula."""
    nomes = []
    for condicao in paciente["condicoes"]:
        nomes.append(NOME_CONDICAO.get(condicao, condicao.lower()))
    if not nomes:
        return "nenhuma informada"
    return ", ".join(nomes)


def listar_pacientes(pacientes, cuidadores):
    """Mostra a tabela de pacientes.

    Recebe: a lista de pacientes e a lista de cuidadores.
    Devolve: nada.
    """
    if not pacientes:
        print("\nNenhum paciente cadastrado.")
        return
    print(f"\n{'Nº':>3}  {'Nome':<28} {'Idade':>5}  {'Condições':<24} Cuidador")
    print("-" * 90)
    for paciente in pacientes:
        print(f"{paciente['id']:>3}  {paciente['nome']:<28} {paciente['idade']:>5}  "
              f"{descrever_condicoes(paciente):<24} {descrever_cuidador(cuidadores, paciente['id_cuidador'])}")
    print(f"\nTotal: {len(pacientes)} pacientes.")


def escolher_paciente(pacientes, cuidadores):
    """Mostra os pacientes e pede o número de um deles.

    Recebe: a lista de pacientes e a lista de cuidadores.
    Devolve: o dicionário do paciente escolhido, ou None se o usuário digitar 0 para voltar.
    """
    listar_pacientes(pacientes, cuidadores)
    while True:
        numero = dados.ler_inteiro("\nNúmero do paciente (0 = voltar): ", 0, 9999)
        if numero == 0:
            return None
        paciente = dados.buscar_por_id(pacientes, numero)
        if paciente is not None:
            return paciente
        print(f"  Não existe paciente com o número {numero}.")


def posologia_ativa(posologia, data_iso):
    """Recebe uma posologia e uma data AAAA-MM-DD; devolve True se o remédio está em uso nessa data."""
    if posologia["data_inicio"] > data_iso:
        return False
    if posologia["data_fim"] is not None and posologia["data_fim"] < data_iso:
        return False
    return True


def posologias_do_paciente(posologias, id_paciente, data_iso):
    """Recebe as posologias, o id do paciente e uma data; devolve as posologias dele ativas nessa data."""
    encontradas = []
    for posologia in posologias:
        if posologia["id_paciente"] == id_paciente and posologia_ativa(posologia, data_iso):
            encontradas.append(posologia)
    return encontradas


def nome_do_remedio(medicamentos, posologia):
    """Recebe o catálogo de medicamentos e uma posologia; devolve o nome do remédio."""
    medicamento = dados.buscar_por_id(medicamentos, posologia["id_medicamento"])
    if medicamento is None:
        return "remédio não encontrado"
    return medicamento["nome"]


def descrever_periodos(periodos):
    """Recebe uma lista de períodos (ex.: ['MANHA', 'NOITE']) e devolve 'manhã 08:00, noite 20:00'."""
    partes = []
    for periodo in periodos:
        partes.append(f"{dados.NOME_PERIODO[periodo]} {dados.HORARIO_PERIODO[periodo]}")
    return ", ".join(partes)


def mostrar_remedios(paciente, posologias, medicamentos):
    """Mostra os remédios em uso pelo paciente hoje.

    Recebe: o paciente, a lista de posologias e o catálogo de medicamentos.
    Devolve: nada.
    """
    em_uso = posologias_do_paciente(posologias, paciente["id"], dados.hoje())
    print(f"\nRemédios de {paciente['nome']} em uso hoje ({dados.data_br(dados.hoje())}):")
    if not em_uso:
        print("  Nenhum remédio em uso.")
        return
    for posologia in em_uso:
        tipo = "uso contínuo" if posologia["tipo_uso"] == "CONTINUO" else f"temporário, até {dados.data_br(posologia['data_fim'])}"
        origem = "com receita" if posologia["origem"] == "RECEITADO" else "COMPRADO POR CONTA"
        print(f"  · {nome_do_remedio(medicamentos, posologia)} · {posologia['quantidade']}")
        print(f"      {descrever_periodos(posologia['periodos'])} · {tipo} · {origem}")


def tela_ver_remedios(banco):
    """Pede um paciente e mostra os remédios dele. Recebe o banco de dados em memória; não devolve nada."""
    paciente = escolher_paciente(banco["pacientes"], banco["cuidadores"])
    if paciente is not None:
        mostrar_remedios(paciente, banco["posologias"], banco["medicamentos"])


def grupos_conhecidos(medicamentos, regras):
    """Recebe o catálogo e as regras de clima; devolve a lista ordenada de todos os grupos de remédio citados."""
    grupos = set()
    for medicamento in medicamentos:
        for grupo in medicamento["grupos"]:
            grupos.add(grupo)
    for regra in regras:
        for grupo in regra["grupos"]:
            grupos.add(grupo)
    return sorted(grupos)


def cadastrar_medicamento_novo(medicamentos, regras):
    """Pergunta nome e grupos de um remédio que não está no catálogo.

    Recebe: o catálogo de medicamentos e as regras de clima.
    Devolve: o dicionário do novo medicamento (ainda não gravado).
    """
    nome = dados.ler_texto("Nome e concentração do remédio (ex.: Atenolol 25 mg): ", 40)
    lista_grupos = grupos_conhecidos(medicamentos, regras)
    print("Grupos de remédio usados nas regras de clima:")
    posicao = 1
    for grupo in lista_grupos:
        print(f"  {posicao} · {grupo}")
        posicao += 1
    grupos = []
    if dados.confirmar("O remédio pertence a algum desses grupos?"):
        for numero in dados.ler_varios_numeros("Números dos grupos, separados por vírgula: ", 1, len(lista_grupos)):
            grupos.append(lista_grupos[numero - 1])
    return {"id": dados.proximo_id(medicamentos), "nome": nome, "grupos": grupos}


def adicionar_remedio(banco):
    """Pergunta os dados de um novo remédio para um paciente e grava depois da confirmação.

    Recebe: o banco de dados em memória (as listas de posologias e medicamentos são alteradas).
    Devolve: True se gravou, False se o usuário cancelou.
    """
    paciente = escolher_paciente(banco["pacientes"], banco["cuidadores"])
    if paciente is None:
        return False
    medicamentos = banco["medicamentos"]

    print("\nCatálogo de remédios:")
    for medicamento in medicamentos:
        grupos = ", ".join(medicamento["grupos"]) if medicamento["grupos"] else "sem regra de clima"
        print(f"  {medicamento['id']:>3} · {medicamento['nome']:<36} {grupos}")
    medicamento = None
    while medicamento is None:
        numero = dados.ler_inteiro("Número do remédio (0 = remédio que não está na lista): ", 0, 9999)
        if numero == 0:
            medicamento = cadastrar_medicamento_novo(medicamentos, banco["regras_clima"])
        else:
            medicamento = dados.buscar_por_id(medicamentos, numero)
            if medicamento is None:
                print(f"  Não existe remédio com o número {numero}.")

    quantidade = dados.ler_texto("Quantidade por dose, como está na receita (ex.: 1 comprimido): ", 30)
    print("Períodos: 1 · manhã (08:00)  2 · almoço (12:00)  3 · tarde (16:00)  4 · noite (20:00)")
    periodos = []
    for numero in dados.ler_varios_numeros("Em quais períodos? Números separados por vírgula (ex.: 1,4): ", 1, 4):
        periodos.append(dados.PERIODOS[numero - 1])
    tipo_uso = dados.escolher_valor("Tipo de uso:", dados.TIPOS_USO)
    origem = dados.escolher_valor("Origem do remédio:", dados.ORIGENS)
    data_inicio = dados.ler_data("Data de início", dados.hoje())
    data_fim = None
    if tipo_uso == "TEMPORARIO":
        data_fim = dados.ler_data("Data de término", data_inicio)
        while data_fim < data_inicio:
            print("  A data de término não pode ser antes do início.")
            data_fim = dados.ler_data("Data de término", data_inicio)

    print(f"\nResumo: {paciente['nome']} vai tomar {medicamento['nome']} ({quantidade})")
    print(f"  {descrever_periodos(periodos)} · {tipo_uso} · {origem} · início {dados.data_br(data_inicio)}"
          + (f" · término {dados.data_br(data_fim)}" if data_fim else ""))
    if not dados.confirmar("Confirmar e gravar?"):
        print("Nada foi gravado.")
        return False

    if dados.buscar_por_id(medicamentos, medicamento["id"]) is None:
        medicamentos.append(medicamento)
        dados.salvar_json("medicamentos", medicamentos)
    posologia = {
        "id": dados.proximo_id(banco["posologias"]),
        "id_paciente": paciente["id"],
        "id_medicamento": medicamento["id"],
        "quantidade": quantidade,
        "periodos": periodos,
        "tipo_uso": tipo_uso,
        "origem": origem,
        "data_inicio": data_inicio,
        "data_fim": data_fim,
    }
    banco["posologias"].append(posologia)
    dados.salvar_json("posologias", banco["posologias"])
    print("Remédio adicionado e gravado em dados/posologias.json.")
    if origem == "POR_CONTA":
        print("Ele vai aparecer no relatório para o médico como remédio comprado por conta.")
    return True
