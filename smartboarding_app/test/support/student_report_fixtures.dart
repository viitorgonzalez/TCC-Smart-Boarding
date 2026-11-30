/// Respostas de `/api/me/reports` no formato do DTO do aluno (sem e-mail).
const resumoDoAluno = {
  'id': 'r1',
  'listDate': '2026-10-14',
  'routeName': 'Rota Universitária',
  'totalEntries': 4,
};

const detalheDoAluno = {
  'id': 'r1',
  'listDate': '2026-10-14',
  'routeName': 'Rota Universitária',
  'totalEntries': 4,
  'roundTrip': 2,
  'toCampus': 1,
  'fromCampus': 1,
  'passengers': [
    {'fullName': 'Ana Souza', 'tripType': 'ROUND_TRIP', 'addedByAdmin': true},
    {'fullName': 'Bia Lima', 'tripType': 'ROUND_TRIP', 'addedByAdmin': false},
    {'fullName': 'Caio Reis', 'tripType': 'TO_CAMPUS', 'addedByAdmin': false},
    {'fullName': 'Davi Melo', 'tripType': 'FROM_CAMPUS', 'addedByAdmin': false},
  ],
  'proposedVehicles': [
    {'label': 'Van 01', 'capacity': 15},
  ],
  'capacityShortfall': 0,
};
